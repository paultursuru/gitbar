# frozen_string_literal: true

require 'json'
require 'open3'

# GHService
# Service to interact with the GitHub API.
class GhService
  def initialize(repo_name:)
    @repo_name = repo_name
  end

  PULL_REQUESTS_LIMIT = 30
  BRANCHES_LIMIT = 30

  # Open pull requests, most recently updated first (capped at PULL_REQUESTS_LIMIT).
  # `gh pr list` can't sort by update date (it sorts by creation), so we use GraphQL
  # and map the result back to the shape `gh pr list --json` used to return.
  def fetch_pull_requests
    owner, repo = @repo_name.split('/', 2)

    output = `#{GH_PATH} api graphql -f owner=#{owner} -f repo=#{repo} -f query='#{graphql_query_for_pull_requests}'`
    data = JSON.parse(output)

    nodes = data.dig('data', 'repository', 'pullRequests', 'nodes') || []
    nodes.map { |node| normalize_pull_request(node) }
  end

  def fetch_status(branch:)
    status = `#{GH_PATH} api repos/#{@repo_name}/commits/#{branch}/status`

    JSON.parse(status)
  end

  # Check Runs (GitHub Actions). The combined commit status endpoint above is
  # blind to Actions, so we fetch them separately and merge the two systems.
  def fetch_check_runs(branch:)
    check_runs = `#{GH_PATH} api repos/#{@repo_name}/commits/#{branch}/check-runs`

    JSON.parse(check_runs)
  rescue JSON::ParserError
    { 'check_runs' => [] }
  end

  # My most recently pushed branches (capped at BRANCHES_LIMIT) that have no PR yet.
  # GitHub can't sort branches by commit date (neither REST nor GraphQL `refs`), so
  # we ask the activity feed, which is sorted by time and filterable by actor.
  def fetch_branches_not_open_prs
    names = recently_pushed_branch_names
    return [] if names.empty?

    owner, repo = @repo_name.split('/', 2)
    output, = Open3.capture2(GH_PATH, 'api', 'graphql', '-f', "owner=#{owner}", '-f', "repo=#{repo}",
                             '-f', "query=#{graphql_query_for_branches(names)}")
    repository = JSON.parse(output).dig('data', 'repository') || {}
    default_branch = repository.dig('defaultBranchRef', 'name')

    names.each_with_index.select do |name, index|
      ref = repository["b#{index}"] # nil when the branch has been deleted
      ref && name != default_branch && ref.dig('target', 'associatedPullRequests', 'totalCount')&.zero?
    end.map(&:first).first(BRANCHES_LIMIT)
  rescue JSON::ParserError
    []
  end

  private

  def normalize_pull_request(node)
    rollup_contexts = node.dig('commits', 'nodes', 0, 'commit', 'statusCheckRollup', 'contexts', 'nodes')

    node.merge(
      'reviews' => node.dig('reviews', 'nodes') || [],
      'reviewRequests' => (node.dig('reviewRequests', 'nodes') || []).map do |request|
        { 'login' => request.dig('requestedReviewer', 'login') }
      end,
      'statusCheckRollup' => rollup_contexts || []
    ).reject { |key, _| key == 'commits' }
  end

  def graphql_query_for_pull_requests
    <<~GRAPHQL
      query($owner: String!, $repo: String!) {
        repository(owner: $owner, name: $repo) {
          pullRequests(states: OPEN, first: #{PULL_REQUESTS_LIMIT}, orderBy: {field: UPDATED_AT, direction: DESC}) {
            nodes {
              title
              number
              url
              updatedAt
              mergeable
              headRefName
              author { login }
              reviews(first: 50) {
                nodes { state body author { login } }
              }
              reviewRequests(first: 20) {
                nodes {
                  requestedReviewer {
                    ... on User { login }
                  }
                }
              }
              commits(last: 1) {
                nodes {
                  commit {
                    statusCheckRollup {
                      contexts(first: 100) {
                        nodes {
                          __typename
                          ... on CheckRun { name status conclusion detailsUrl }
                          ... on StatusContext { context state targetUrl }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    GRAPHQL
  end

  def recently_pushed_branch_names
    output, = Open3.capture2(GH_PATH, 'api', "repos/#{@repo_name}/activity?actor=#{USERNAME}&per_page=100")
    events = JSON.parse(output)
    return [] unless events.is_a?(Array)

    events.select { |event| %w[push branch_creation].include?(event['activity_type']) }
          .map { |event| event['ref'].to_s.delete_prefix('refs/heads/') }
          .reject(&:empty?)
          .uniq
  rescue JSON::ParserError
    []
  end

  # One aliased `ref` lookup per branch, in a single request (deleted branches come back nil,
  # which is why we check them all before cutting to BRANCHES_LIMIT).
  def graphql_query_for_branches(names)
    lookups = names.each_with_index.map do |name, index|
      <<~REF
        b#{index}: ref(qualifiedName: #{"refs/heads/#{name}".to_json}) {
          target { ... on Commit { associatedPullRequests(first: 1) { totalCount } } }
        }
      REF
    end

    <<~GRAPHQL
      query($owner: String!, $repo: String!) {
        repository(owner: $owner, name: $repo) {
          defaultBranchRef { name }
          #{lookups.join}
        }
      }
    GRAPHQL
  end
end
