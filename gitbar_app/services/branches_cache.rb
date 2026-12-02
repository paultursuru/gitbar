# frozen_string_literal: true

require 'json'

# BranchesCache
# Branches without a PR change rarely but cost two `gh` calls per repository,
# so their list is cached on disk for a few minutes. Safe to use from several threads.
class BranchesCache
  TTL = 300 # seconds
  PATH = File.join(__dir__, '..', 'config', 'branches_cache.json')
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
    JSON.parse(File.read(PATH))
  rescue Errno::ENOENT, JSON::ParserError
    {}
  end

  # Atomic write so a concurrent plugin run never reads a half-written file.
  def self.write(data)
    tmp = "#{PATH}.#{Process.pid}.tmp"
    File.write(tmp, data.to_json)
    File.rename(tmp, PATH)
  end
end
