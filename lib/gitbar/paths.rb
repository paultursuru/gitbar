# frozen_string_literal: true

require 'fileutils'

module Gitbar
  # Where GitBar keeps the files that belong to the user (never inside the code,
  # which Homebrew replaces on every upgrade). Set GITBAR_HOME to use another folder.
  module Paths
    module_function

    def home
      ENV['GITBAR_HOME'] || File.join(Dir.home, '.config', 'gitbar')
    end

    def settings
      File.join(home, 'settings.json')
    end

    def view
      File.join(home, 'view.json')
    end

    def branches_cache
      File.join(home, 'branches_cache.json')
    end

    # Where xbar looks for plugins (can be changed in the xbar preferences).
    def plugins_dir
      ENV['GITBAR_PLUGINS_DIR'] || File.join(Dir.home, 'Library', 'Application Support', 'xbar', 'plugins')
    end

    def ensure_home!
      FileUtils.mkdir_p(home)
    end
  end
end
