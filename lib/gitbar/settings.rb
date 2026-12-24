# frozen_string_literal: true

require 'json'
require_relative 'errors'
require_relative 'paths'
require_relative 'atomic_file'

module Gitbar
  # The user's settings.json: refresh rate and tracked repositories.
  # Unknown keys are kept as they are when saving.
  class Settings
    DEFAULT_REFRESH = '1m'
    REFRESH_FORMAT = /\A\d+[smhd]\z/.freeze
    REPOSITORY_FORMAT = %r{\A[\w.-]+/[\w.-]+\z}.freeze

    def self.load(path: Paths.settings)
      return new({}, path: path) unless File.exist?(path)

      data = JSON.parse(File.read(path))
      raise Error, "#{path} must contain a JSON object" unless data.is_a?(Hash)

      new(data, path: path)
    rescue JSON::ParserError => e
      raise Error, "#{path} is not valid JSON (#{e.message.lines.first.strip})"
    end

    attr_reader :path

    def initialize(data, path: Paths.settings)
      @data = data
      @path = path
    end

    def refresh
      @data['refresh'] || DEFAULT_REFRESH
    end

    def refresh=(value)
      raise UsageError, "Invalid refresh '#{value}' (expected a number and s, m, h or d, e.g. 30s, 1m, 2h)" unless value.to_s.match?(REFRESH_FORMAT)

      @data['refresh'] = value.to_s
    end

    def repositories
      @data['repositories'] ||= []
    end

    def find_repository(name)
      repositories.find { |repository| repository['name'].to_s.casecmp?(name.to_s) }
    end

    def add_repository(name:, default_branch:, local_path: nil)
      raise UsageError, "Invalid repository name '#{name}' (expected owner/name)" unless name.to_s.match?(REPOSITORY_FORMAT)
      raise Error, "#{name} is already tracked" if find_repository(name)

      repository = { 'name' => name, 'default_branch' => default_branch }
      repository['local_path'] = local_path if local_path
      repositories << repository
      repository
    end

    def remove_repository(name)
      repository = find_repository(name) or raise Error, "#{name} is not tracked"
      repositories.delete(repository)
    end

    def update_repository(name, default_branch: nil, local_path: nil)
      repository = find_repository(name) or raise Error, "#{name} is not tracked"
      repository['default_branch'] = default_branch if default_branch
      repository['local_path'] = local_path if local_path
      repository
    end

    # Returns a list of problems (empty when the settings are fine).
    def validate
      errors = []
      errors << "refresh '#{refresh}' is invalid (e.g. 30s, 1m, 2h)" unless refresh.to_s.match?(REFRESH_FORMAT)
      unless repositories.is_a?(Array)
        return errors << "'repositories' must be a list"
      end

      names = []
      repositories.each_with_index do |repository, index|
        unless repository.is_a?(Hash) && repository['name'].to_s.match?(REPOSITORY_FORMAT)
          errors << "repositories[#{index}]: 'name' must look like owner/name"
          next
        end
        errors << "#{repository['name']}: missing 'default_branch'" if repository['default_branch'].to_s.empty?
        errors << "#{repository['name']} is listed twice" if names.include?(repository['name'].downcase)
        names << repository['name'].downcase
      end
      errors
    end

    def to_h
      { 'refresh' => refresh, 'repositories' => repositories }.merge(@data.reject { |key, _| %w[refresh repositories].include?(key) })
    end

    def save
      AtomicFile.write(path, "#{JSON.pretty_generate(to_h)}\n")
    end
  end
end
