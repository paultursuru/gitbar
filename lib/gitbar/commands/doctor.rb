# frozen_string_literal: true

require_relative 'base'
require_relative '../settings'
require_relative '../shim'
require_relative '../shell'
require_relative '../config/setup'

module Gitbar
  module Commands
    # gitbar doctor: checks everything GitBar needs and says how to fix what is missing.
    class Doctor < Base
      Check = Struct.new(:state, :label, :hint)

      XBAR_LOCATIONS = ['/Applications/xbar.app', '~/Applications/xbar.app'].freeze

      def call
        options = parse_options('gitbar doctor [--plugins-dir DIR]') { |parser, opts| parser.on('--plugins-dir DIR', 'xbar plugins folder') { |dir| opts[:plugins_dir] = dir } }
        @plugins_dir = options[:plugins_dir] || Paths.plugins_dir

        checks = [*github_checks, *xbar_checks, *settings_checks]
        checks.each { |check| print_check(check) }
        failed = checks.count { |check| check.state == :fail }
        out.puts
        out.puts(failed.zero? ? 'Everything looks fine.' : "#{failed} problem#{'s' if failed > 1} to fix.")
        failed.zero? ? 0 : 1
      end

      private

      def github_checks
        gh = Shell.gh('--version')
        return [Check.new(:fail, 'GitHub CLI (gh) not found', 'brew install gh')] unless gh.success?

        auth = Shell.gh('auth', 'status')
        checks = [Check.new(:ok, 'GitHub CLI (gh) found')]
        checks << (auth.success? ? Check.new(:ok, 'Logged in to GitHub') : Check.new(:fail, 'Not logged in to GitHub', 'gh auth login'))
        username = Shell.gh('config', 'get', 'user', '-h', 'github.com').stdout.strip
        checks << (username.empty? ? Check.new(:fail, 'GitHub username not found', 'gh auth login') : Check.new(:ok, "GitHub username: #{username}"))
        reachable = Shell.gh('api', 'rate_limit').success?
        checks << (reachable ? Check.new(:ok, 'GitHub is reachable') : Check.new(:fail, 'Cannot reach the GitHub API', 'Check your connection and gh auth status'))
        checks
      end

      def xbar_checks
        installed = XBAR_LOCATIONS.any? { |path| File.exist?(File.expand_path(path)) }
        checks = [installed ? Check.new(:ok, 'xbar installed') : Check.new(:warn, 'xbar not found in /Applications', 'brew install --cask xbar')]
        checks << (File.directory?(@plugins_dir) ? Check.new(:ok, "Plugins folder: #{abbreviate_home(@plugins_dir)}") : Check.new(:warn, "Plugins folder not found: #{abbreviate_home(@plugins_dir)}", 'Run gitbar install (or pass --plugins-dir if you changed it in xbar)'))
        checks.concat(shim_checks)
      end

      def shim_checks
        shims = Shim.existing(dir: @plugins_dir)
        checks = []
        if shims.empty?
          checks << Check.new(:fail, 'GitBar plugin not installed in xbar', 'gitbar install')
        elsif shims.size > 1
          checks << Check.new(:fail, "Several GitBar plugins in xbar: #{shims.map { |path| File.basename(path) }.join(', ')}", 'gitbar install keeps only one')
        else
          checks << (File.executable?(shims.first) ? Check.new(:ok, "Plugin installed: #{File.basename(shims.first)}") : Check.new(:fail, 'Plugin is not executable', 'gitbar install'))
          target = File.read(shims.first)[/^exec (\S+) run$/, 1].to_s.delete('\\')
          checks << (File.executable?(target) ? Check.new(:ok, 'Plugin points to an existing gitbar') : Check.new(:fail, "Plugin points to #{target.empty? ? 'nothing' : target}, which does not exist", 'gitbar install'))
        end
        legacy = Shim.legacy(dir: @plugins_dir)
        checks << Check.new(:fail, "Old GitBar plugin still in xbar (shows up twice): #{legacy.map { |path| File.basename(path) }.join(', ')}", 'gitbar install --yes') unless legacy.empty?
        checks
      end

      def settings_checks
        settings = Settings.load
        errors = settings.validate
        return errors.map { |error| Check.new(:fail, "Settings: #{error}", 'gitbar config edit') } unless errors.empty?

        count = settings.repositories.size
        [Check.new(:ok, "Settings valid: #{abbreviate_home(settings.path)}"),
         count.zero? ? Check.new(:warn, 'No repository tracked yet', 'gitbar repo add owner/name') : Check.new(:ok, "#{count} repositor#{count > 1 ? 'ies' : 'y'} tracked")]
      rescue Error => e
        [Check.new(:fail, "Settings unreadable: #{e.message}", 'gitbar config edit')]
      end

      def print_check(check)
        icon = { ok: '✓', warn: '!', fail: '✗' }.fetch(check.state)
        out.puts "#{icon} #{check.label}"
        out.puts "    → #{check.hint}" if check.hint
      end
    end
  end
end
