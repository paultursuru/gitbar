# frozen_string_literal: true

require 'json'
require 'shellwords'
require_relative 'base'
require_relative '../settings'
require_relative '../shim'

module Gitbar
  module Commands
    # gitbar config show | path | edit | validate | set
    class Config < Base
      SUBCOMMANDS = %w[show path edit validate set].freeze

      def call
        subcommand = args.shift
        usage!("Usage: gitbar config #{SUBCOMMANDS.join('|')}") unless SUBCOMMANDS.include?(subcommand)

        send("run_#{subcommand}")
      end

      private

      def run_show
        options = parse_options('gitbar config show [--json]') { |parser, opts| parser.on('--json', 'Print the settings as JSON') { opts[:json] = true } }
        settings = Settings.load
        if options[:json]
          out.puts JSON.pretty_generate(settings.to_h)
          return 0
        end

        out.puts "File:    #{abbreviate_home(settings.path)}#{' (not created yet)' unless File.exist?(settings.path)}"
        out.puts "Refresh: #{settings.refresh}"
        out.puts "Repositories (#{settings.repositories.size}):"
        settings.repositories.each do |repository|
          out.puts "  #{repository['name']}  [#{repository['default_branch']}]  #{repository['local_path']}".rstrip
        end
        0
      end

      def run_path
        out.puts Paths.home
        0
      end

      def run_edit
        editor = ENV['VISUAL'] || ENV['EDITOR']
        raise Error, 'No editor configured: set $EDITOR (e.g. export EDITOR=nano)' if editor.to_s.strip.empty?

        settings = Settings.load
        settings.save unless File.exist?(settings.path)
        raise Error, "Could not run #{editor}" unless Shell.interactive(*Shellwords.split(editor), settings.path)

        0
      end

      def run_validate
        settings = Settings.load
        errors = settings.validate
        warnings = settings.repositories.select { |repository| repository.is_a?(Hash) && repository['local_path'] }
                           .reject { |repository| File.directory?(File.expand_path(repository['local_path'])) }
                           .map { |repository| "#{repository['name']}: local_path #{repository['local_path']} does not exist" }

        warnings.each { |warning| out.puts "! #{warning}" }
        errors.each { |error| err.puts "✗ #{error}" }
        out.puts "✓ #{abbreviate_home(settings.path)} is valid" if errors.empty?
        errors.empty? ? 0 : 1
      end

      def run_set
        options = parse_options('gitbar config set refresh VALUE [--plugins-dir DIR]') do |parser, opts|
          parser.on('--plugins-dir DIR', 'xbar plugins folder') { |dir| opts[:plugins_dir] = dir }
        end
        key, value = args
        usage!('Usage: gitbar config set refresh VALUE') unless key && value
        usage!("Unknown setting '#{key}' (only 'refresh' can be set)") unless key == 'refresh'

        settings = Settings.load
        settings.refresh = value
        settings.save
        renamed = Shim.rename(dir: options[:plugins_dir] || Paths.plugins_dir, refresh: settings.refresh)
        out.puts "Refresh set to #{settings.refresh}"
        out.puts "Plugin renamed to #{File.basename(renamed)}" if renamed
        out.puts 'Plugin not installed yet: run gitbar install' unless renamed
        0
      end
    end
  end
end
