# frozen_string_literal: true

require 'json'
require_relative '../paths'
require_relative '../atomic_file'

# BranchesCache
# Branches without a PR change rarely but cost two `gh` calls per repository,
# so their list is cached on disk for a few minutes. Safe to use from several threads.
class BranchesCache
  TTL = 300 # seconds
  MUTEX = Mutex.new

  # Returns the cached branches of `repo_name` if fresh, otherwise yields to compute them.
  def self.fetch(repo_name:)
    cached = MUTEX.synchronize { read[repo_name] }
    return cached['branches'] if cached && Time.now.to_i - cached['fetched_at'].to_i < TTL

    branches = yield
    MUTEX.synchronize { write(read.merge(repo_name => { 'fetched_at' => Time.now.to_i, 'branches' => branches })) }
    branches
  end

  def self.read
    JSON.parse(File.read(Gitbar::Paths.branches_cache))
  rescue Errno::ENOENT, JSON::ParserError
    {}
  end

  def self.write(data)
    Gitbar::AtomicFile.write(Gitbar::Paths.branches_cache, data.to_json)
  end
end
