# frozen_string_literal: true

# xbar may start plugins without LANG, which makes Ruby read what `gh` prints (accents,
# emojis in PR titles) as US-ASCII and crash. GitHub always speaks UTF-8.
Encoding.default_external = Encoding::UTF_8

require_relative 'errors'
require_relative 'version'
require_relative 'paths'
require_relative 'commands/base'
require_relative 'commands/version'
require_relative 'commands/run'
require_relative 'commands/config'
require_relative 'commands/repo'
require_relative 'commands/install'
require_relative 'commands/uninstall'
require_relative 'commands/doctor'

module Gitbar
  # Dispatches `gitbar <command>` to its class and turns errors into exit codes.
  class CLI
    COMMANDS = {
      'run' => Commands::Run,
      'install' => Commands::Install,
      'uninstall' => Commands::Uninstall,
      'doctor' => Commands::Doctor,
      'config' => Commands::Config,
      'repo' => Commands::Repo,
      'version' => Commands::Version
    }.freeze

    USAGE = <<~TEXT
      GitBar #{VERSION}: your GitHub pull requests and branches in the xbar menu bar.

      Usage: gitbar <command> [options]

      Commands:
        install      Create the config and add the plugin to xbar
        uninstall    Remove the plugin from xbar (--purge also deletes your settings)
        doctor       Check that everything GitBar needs is in place
        config       show | path | edit | validate | set refresh VALUE
        repo         list | add owner/name | remove owner/name | set owner/name
        run          Print the menu (this is what xbar runs)
        version      Print the version

      Run `gitbar <command> --help` for the options of a command.
    TEXT

    def self.start(argv, out: $stdout, err: $stderr, input: $stdin)
      new(argv, out: out, err: err, input: input).start
    end

    def initialize(argv, out:, err:, input:)
      @argv = argv.dup
      @out = out
      @err = err
      @input = input
    end

    def start
      name = @argv.shift
      return help(name.nil? ? 2 : 0) if name.nil? || %w[help -h --help].include?(name)
      return COMMANDS['version'].new([], out: @out, err: @err).call if %w[-v --version].include?(name)

      command = COMMANDS[name] or raise UsageError, "Unknown command '#{name}'"
      command.new(@argv, out: @out, err: @err, input: @input).call
    rescue UsageError => e
      @err.puts "gitbar: #{e.message}"
      @err.puts 'Run `gitbar --help` for the list of commands.' if e.message.start_with?('Unknown command')
      2
    rescue Error => e
      @err.puts "gitbar: #{e.message}"
      1
    rescue OptionParser::InvalidOption, OptionParser::MissingArgument => e
      @err.puts "gitbar: #{e.message}"
      2
    end

    private

    def help(code)
      (code.zero? ? @out : @err).puts USAGE
      code
    end
  end
end
