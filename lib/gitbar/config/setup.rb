# frozen_string_literal: true

require 'json'
require 'socket'
require_relative '../paths'
require_relative '../settings'
require_relative '../atomic_file'

# This class is responsible for managing the initial setup and configuration
# of the Gitbar application. It handles loading settings, ensuring necessary
# configurations are present, and preparing the application environment.
class Setup
  # check weither GH is installed with brew or local
  def self.gh_path
    # which returns "whatever not found" if whatever is not installed.
    gh_cli_path = `which gh`.strip

    # In case "which" does not work, we test two common paths for gh
    if gh_cli_path.empty? || gh_cli_path.match?(/not found/)
      if File.exist?('/opt/homebrew/bin/gh')
        gh_cli_path = '/opt/homebrew/bin/gh'
      elsif File.exist?('/usr/local/bin/gh')
        gh_cli_path = '/usr/local/bin/gh'
      end
    end

    # If gh_cli_path is still empty..
    raise 'GitHub CLI (gh) not found. Please install it to use Gitbar.' if gh_cli_path.empty? || gh_cli_path.match?(/not found/)

    gh_cli_path
  end

  def self.fetch_username
    whoami = `#{GH_PATH} config get user -h github.com`
    whoami.strip
  end

  # Returns the settings as a Hash ('repositories' is empty when nothing is configured yet).
  def self.load_settings
    Gitbar::Settings.load.to_h
  end

  def self.load_full_view_array
    # Loading the last persisted view in case the connection is lost.
    path = Gitbar::Paths.view
    Gitbar::AtomicFile.write(path, '[]') unless File.exist?(path)
    JSON.parse(File.read(path))
  rescue JSON::ParserError
    []
  end

  # A plain TCP connection to github.com: no external program needed (`ping` lives in
  # /sbin, which is not in the minimal PATH xbar gives to plugins) and a timeout, so an
  # offline laptop doesn't make the menu hang.
  def self.check_connection
    Socket.tcp('github.com', 443, connect_timeout: 3, &:close)
    true
  rescue SystemCallError, SocketError, IOError
    puts '⚠️ No connection to GitHub' # Will be displayed as plugin header
    false
  end
end
