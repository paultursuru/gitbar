# frozen_string_literal: true

require_relative 'base'
require_relative '../settings'
require_relative '../config/setup'
require_relative '../view'
require_relative '../controller'

module Gitbar
  module Commands
    # What xbar executes: fetches the data and prints the menu.
    class Run < Base
      def call
        # The models and services read these two as global constants.
        define_constant(:GH_PATH, Setup.gh_path)
        define_constant(:USERNAME, Setup.fetch_username)

        settings = load_settings
        return 0 unless settings

        return print_menu('No repository to follow yet', 'Run in a terminal: gitbar repo add owner/name') if settings.repositories.empty?

        connected = Setup.check_connection
        if connected
          repositories = Controller.new(repositories_data: settings.repositories).fetch_repositories
          view = View.new(repositories: repositories, full_view_array: [])
          view.prepare_full_view
          Controller.new(repositories_data: []).persist_view(view: view)
        else
          view = View.new(repositories: [], full_view_array: Setup.load_full_view_array, offline: true)
        end
        view.display
        0
      end

      private

      def load_settings
        Settings.load
      rescue Error => e
        print_menu('GitBar cannot read its settings', e.message, 'Check them with: gitbar config validate')
        nil
      end

      def print_menu(*lines)
        out.puts '⚠️ GitBar | size=12'
        out.puts '---'
        lines.each { |line| out.puts line.tr('|', ' ') }
        0
      end

      def define_constant(name, value)
        Object.send(:remove_const, name) if Object.const_defined?(name, false)
        Object.const_set(name, value)
      end
    end
  end
end
