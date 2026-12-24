# frozen_string_literal: true

require 'tmpdir'
require 'json'
require_relative '../lib/gitbar/models/repository'
require_relative '../lib/gitbar/config/setup'
require_relative '../lib/gitbar/cli'
require_relative 'support/cli_helper'

GH_PATH = 'gh' unless defined?(GH_PATH)
USERNAME = 'test' unless defined?(USERNAME)

RSpec.configure do |config|
  # Every example runs in a throwaway HOME: no spec ever touches the real config,
  # the real xbar plugins folder or the real branches cache.
  config.around do |example|
    Dir.mktmpdir('gitbar-spec') do |tmp|
      saved = ENV.to_h.slice('HOME', 'GITBAR_HOME', 'GITBAR_PLUGINS_DIR', 'EDITOR', 'VISUAL')
      ENV['HOME'] = tmp
      ENV['GITBAR_HOME'] = File.join(tmp, '.config', 'gitbar')
      ENV['GITBAR_PLUGINS_DIR'] = File.join(tmp, 'plugins')
      ENV.delete('EDITOR')
      ENV.delete('VISUAL')
      example.run
    ensure
      %w[HOME GITBAR_HOME GITBAR_PLUGINS_DIR EDITOR VISUAL].each { |key| ENV.delete(key) }
      saved.each { |key, value| ENV[key] = value }
    end
  end
end
