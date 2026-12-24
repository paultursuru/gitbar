# frozen_string_literal: true

require 'stringio'

# run_cli('repo', 'list') => [exit_code, stdout, stderr]
module CliHelper
  def run_cli(*argv, input: StringIO.new)
    out = StringIO.new
    err = StringIO.new
    code = Gitbar::CLI.start(argv, out: out, err: err, input: input)
    [code, out.string, err.string]
  end

  def write_settings(data)
    Gitbar::AtomicFile.write(Gitbar::Paths.settings, JSON.generate(data))
  end

  def read_settings
    JSON.parse(File.read(Gitbar::Paths.settings))
  end

  def gh_result(stdout: '', stderr: '', success: true)
    Gitbar::Shell::Result.new(stdout: stdout, stderr: stderr, success: success)
  end
end

RSpec.configure { |config| config.include CliHelper }
