# frozen_string_literal: true

require 'json'
require_relative 'base'
require_relative '../settings'
require_relative '../shell'

module Gitbar
  module Commands
    # gitbar repo list | add | remove | set
    class Repo < Base
      SUBCOMMANDS = %w[list add remove set].freeze

      def call
        subcommand = args.shift
        usage!("Usage: gitbar repo #{SUBCOMMANDS.join('|')}") unless SUBCOMMANDS.include?(subcommand)

        send("run_#{subcommand}")
      end

      private

      def run_list
        options = parse_options('gitbar repo list [--json]') { |parser, opts| parser.on('--json', 'Print as JSON') { opts[:json] = true } }
        repositories = Settings.load.repositories
        if options[:json]
          out.puts JSON.pretty_generate(repositories)
        elsif repositories.empty?
          out.puts 'No repository tracked yet. Add one with: gitbar repo add owner/name'
        else
          repositories.each { |repository| out.puts "#{repository['name']}  [#{repository['default_branch']}]  #{repository['local_path']}".rstrip }
        end
        0
      end

      def run_add
        options = parse_options('gitbar repo add owner/name [--branch BRANCH] [--path PATH] [--no-check]') do |parser, opts|
          parser.on('--branch BRANCH', 'Default branch (detected with gh by default)') { |branch| opts[:branch] = branch }
          parser.on('--path PATH', 'Local checkout (detected from the current folder by default)') { |path| opts[:path] = path }
          parser.on('--no-check', 'Do not ask GitHub (requires --branch)') { opts[:no_check] = true }
        end
        name = args.shift or usage!('Usage: gitbar repo add owner/name')
        settings = Settings.load
        raise Error, "#{name} is already tracked" if settings.find_repository(name)

        branch = options[:branch]
        if options[:no_check]
          usage!('--no-check requires --branch') unless branch
        else
          info = fetch_repository_info(name)
          name = info['nameWithOwner'] || name
          branch ||= info.dig('defaultBranchRef', 'name')
        end

        settings.add_repository(name: name, default_branch: branch, local_path: absolute_path(options[:path]) || detect_local_path(name))
        settings.save
        repository = settings.find_repository(name)
        out.puts "Added #{name} (#{branch})#{" at #{repository['local_path']}" if repository['local_path']}"
        0
      end

      def run_remove
        parse_options('gitbar repo remove owner/name')
        name = args.shift or usage!('Usage: gitbar repo remove owner/name')
        settings = Settings.load
        removed = settings.remove_repository(name)
        settings.save
        out.puts "Removed #{removed['name']}"
        0
      end

      def run_set
        options = parse_options('gitbar repo set owner/name [--branch BRANCH] [--path PATH]') do |parser, opts|
          parser.on('--branch BRANCH', 'Default branch') { |branch| opts[:branch] = branch }
          parser.on('--path PATH', 'Local checkout') { |path| opts[:path] = path }
        end
        name = args.shift or usage!('Usage: gitbar repo set owner/name [--branch BRANCH] [--path PATH]')
        usage!('Nothing to change: give --branch and/or --path') unless options[:branch] || options[:path]

        settings = Settings.load
        repository = settings.update_repository(name, default_branch: options[:branch], local_path: absolute_path(options[:path]))
        settings.save
        out.puts "Updated #{repository['name']}"
        0
      end

      def fetch_repository_info(name)
        result = Shell.gh('repo', 'view', name, '--json', 'nameWithOwner,defaultBranchRef')
        unless result.success?
          reason = result.stderr.to_s.lines.first.to_s.strip
          raise Error, "Cannot access #{name} with gh#{": #{reason}" unless reason.empty?} (use --no-check --branch BRANCH to skip this check)"
        end

        JSON.parse(result.stdout)
      rescue JSON::ParserError
        raise Error, "Unexpected answer from gh for #{name}"
      end

      # xbar does not run from the user's current folder: a relative path (`--path .`) must be resolved now.
      def absolute_path(path)
        path && abbreviate_home(File.expand_path(path))
      end

      # When run inside a checkout of that repository, use its folder.
      def detect_local_path(name)
        origin = Shell.capture('git', 'remote', 'get-url', 'origin')
        return nil unless origin.success? && origin.stdout.strip.match?(%r{github\.com[:/]#{Regexp.escape(name)}(\.git)?\z}i)

        top = Shell.capture('git', 'rev-parse', '--show-toplevel')
        top.success? ? abbreviate_home(top.stdout.strip) : nil
      end
    end
  end
end
