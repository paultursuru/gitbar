# frozen_string_literal: true

require 'fileutils'
require 'shellwords'
require_relative 'paths'
require_relative 'shell'
require_relative 'version'

module Gitbar
  # The one-line script xbar executes. It only calls the installed `gitbar`,
  # so `brew upgrade gitbar` is enough to update the plugin.
  module Shim
    BIN_CANDIDATES = ['/opt/homebrew/bin/gitbar', '/usr/local/bin/gitbar'].freeze

    module_function

    def filename(refresh)
      "gitbar.#{refresh}.sh"
    end

    def existing(dir:)
      Dir.glob(File.join(dir, 'gitbar.*.sh')).sort
    end

    # Plugin files and folders left by the old copy_to_plugins.sh install.
    def legacy(dir:)
      (Dir.glob(File.join(dir, 'gitbar.*.rb')) + [File.join(dir, 'gitbar_app')].select { |path| File.directory?(path) }).sort
    end

    # xbar has a minimal PATH: the shim must point to an absolute path. The Homebrew
    # prefix is stable across upgrades (unlike the versioned Cellar folder).
    def gitbar_bin
      prefix = Shell.capture('brew', '--prefix')
      candidates = []
      candidates << File.join(prefix.stdout.strip, 'bin', 'gitbar') if prefix.success? && !prefix.stdout.strip.empty?
      candidates.concat(BIN_CANDIDATES)
      candidates.find { |path| File.executable?(path) } || File.expand_path($PROGRAM_NAME)
    end

    def content(bin:)
      <<~SHIM
        #!/bin/bash
        # <xbar.title>GitBar</xbar.title>
        # <xbar.version>v#{VERSION}</xbar.version>
        # <xbar.author>Paul Lahana</xbar.author>
        # <xbar.author.github>paultursuru</xbar.author.github>
        # <xbar.desc>Follow your GitHub pull requests and branches</xbar.desc>
        # <xbar.dependencies>gitbar, gh</xbar.dependencies>
        exec #{bin.shellescape} run
      SHIM
    end

    # Writes the shim and removes any other GitBar shim (e.g. with another refresh rate).
    def install(dir:, refresh:, bin: gitbar_bin)
      FileUtils.mkdir_p(dir)
      target = File.join(dir, filename(refresh))
      (existing(dir: dir) - [target]).each { |path| File.delete(path) }
      File.write(target, content(bin: bin))
      File.chmod(0o755, target)
      target
    end

    # Renames the installed shim to a new refresh rate. Returns nil when none is installed.
    def rename(dir:, refresh:)
      current = existing(dir: dir).first
      return nil unless current

      target = File.join(dir, filename(refresh))
      File.rename(current, target) unless current == target
      target
    end

    def remove(dir:)
      existing(dir: dir).each { |path| File.delete(path) }
    end
  end
end
