# frozen_string_literal: true

require 'fileutils'
require 'json'
require_relative 'base'
require_relative '../settings'
require_relative '../shim'

module Gitbar
  module Commands
    # gitbar install: creates the config and puts the shim in xbar's plugins folder.
    class Install < Base
      def call
        options = parse_options('gitbar install [--plugins-dir DIR] [--refresh 1m] [--yes]') do |parser, opts|
          parser.on('--plugins-dir DIR', 'xbar plugins folder') { |dir| opts[:plugins_dir] = dir }
          parser.on('--refresh RATE', 'Refresh rate, e.g. 30s, 1m, 2h') { |rate| opts[:refresh] = rate }
          parser.on('-y', '--yes', 'Do not ask before removing an old plugin') { opts[:yes] = true }
        end
        plugins_dir = options[:plugins_dir] || Paths.plugins_dir

        legacy = Shim.legacy(dir: plugins_dir)
        import_legacy_settings(plugins_dir)
        settings = Settings.load
        settings.refresh = options[:refresh] if options[:refresh]
        settings.save

        remove_legacy(legacy, assume_yes: options[:yes])
        shim = Shim.install(dir: plugins_dir, refresh: settings.refresh)

        out.puts "Config:  #{abbreviate_home(settings.path)}"
        out.puts "Plugin:  #{abbreviate_home(shim)}"
        out.puts
        out.puts(settings.repositories.empty? ? 'Next: gitbar repo add owner/name' : "Tracking #{settings.repositories.size} repositories.")
        out.puts 'Then refresh xbar (or wait for the next refresh). Check everything with: gitbar doctor'
        0
      end

      private

      # Colleagues coming from the old install keep their repositories.
      def import_legacy_settings(plugins_dir)
        return if File.exist?(Paths.settings)

        old = File.join(plugins_dir, 'gitbar_app', 'config', 'settings.json')
        return unless File.exist?(old)

        data = JSON.parse(File.read(old))
        AtomicFile.write(Paths.settings, "#{JSON.pretty_generate(data)}\n")
        out.puts "Imported your settings from #{abbreviate_home(old)}"
      rescue JSON::ParserError
        err.puts "Could not import #{abbreviate_home(old)}: not valid JSON, starting from an empty configuration"
      end

      def remove_legacy(legacy, assume_yes:)
        return if legacy.empty?

        out.puts 'Found the old GitBar plugin (it would show up twice in the menu bar):'
        legacy.each { |path| out.puts "  #{abbreviate_home(path)}" }
        unless assume_yes || confirm?('Remove it?')
          out.puts 'Left in place. Remove it later, or re-run with --yes.'
          return
        end

        legacy.each { |path| FileUtils.rm_rf(path) }
        out.puts 'Old plugin removed.'
      end

      def confirm?(question)
        return false unless input.respond_to?(:tty?) && input.tty?

        out.print "#{question} [y/N] "
        %w[y yes].include?(input.gets.to_s.strip.downcase)
      end
    end
  end
end
