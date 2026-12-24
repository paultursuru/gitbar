# frozen_string_literal: true

require 'open3'

module Gitbar
  # Every call to an external program goes through here, so specs can stub it.
  module Shell
    Result = Struct.new(:stdout, :stderr, :success, keyword_init: true) do
      def success?
        success
      end
    end

    module_function

    def capture(*command)
      stdout, stderr, status = Open3.capture3(*command)
      Result.new(stdout: stdout, stderr: stderr, success: status.success?)
    rescue SystemCallError => e
      Result.new(stdout: '', stderr: e.message, success: false)
    end

    # Runs the GitHub CLI.
    def gh(*args)
      capture(Setup.gh_path, *args)
    rescue RuntimeError => e # gh not installed
      Result.new(stdout: '', stderr: e.message, success: false)
    end

    # Runs a program attached to the terminal (an editor, for instance).
    def interactive(*command)
      system(*command)
    end
  end
end
