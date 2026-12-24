# frozen_string_literal: true

require 'fileutils'
require_relative 'base'
require_relative '../paths'
require_relative '../shim'

module Gitbar
  module Commands
    # gitbar uninstall: removes the shim, and with --purge the files GitBar created.
    class Uninstall < Base
      def call
        options = parse_options('gitbar uninstall [--plugins-dir DIR] [--purge]') do |parser, opts|
          parser.on('--plugins-dir DIR', 'xbar plugins folder') { |dir| opts[:plugins_dir] = dir }
          parser.on('--purge', 'Also delete your settings and caches') { opts[:purge] = true }
        end

        removed = Shim.existing(dir: options[:plugins_dir] || Paths.plugins_dir)
        Shim.remove(dir: options[:plugins_dir] || Paths.plugins_dir)
        out.puts(removed.empty? ? 'No GitBar plugin found in xbar.' : "Removed #{removed.map { |path| abbreviate_home(path) }.join(', ')}")
        purge if options[:purge]
        0
      end

      private

      # Only the files GitBar writes: never the whole folder, which GITBAR_HOME may point anywhere.
      def purge
        [Paths.settings, Paths.view, Paths.branches_cache].each { |path| FileUtils.rm_f(path) }
        Dir.rmdir(Paths.home) if Dir.exist?(Paths.home) && Dir.empty?(Paths.home)
        out.puts "Deleted your GitBar settings and caches (#{abbreviate_home(Paths.home)})."
      end
    end
  end
end
