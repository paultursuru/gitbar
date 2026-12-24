# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Gitbar::CLI do
  it 'reads what gh prints as UTF-8 even when xbar starts it without LANG' do
    expect(Encoding.default_external).to eq(Encoding::UTF_8)
  end

  it 'prints the version' do
    expect(run_cli('version')).to eq([0, "#{Gitbar::VERSION}\n", ''])
    expect(run_cli('--version').first).to eq(0)
  end

  it 'prints the help on request' do
    code, out, = run_cli('--help')
    expect(code).to eq(0)
    expect(out).to include('Usage: gitbar <command>', 'install', 'doctor', 'repo')
  end

  it 'shows the usage on stderr and exits 2 without a command' do
    code, out, err = run_cli
    expect([code, out]).to eq([2, ''])
    expect(err).to include('Usage: gitbar <command>')
  end

  it 'exits 2 on an unknown command' do
    code, _out, err = run_cli('nope')
    expect(code).to eq(2)
    expect(err).to include("Unknown command 'nope'", '--help')
  end

  it 'exits 2 on an unknown option' do
    expect(run_cli('repo', 'list', '--bogus').first).to eq(2)
  end

  it 'exits 1 on a regular error' do
    Gitbar::AtomicFile.write(Gitbar::Paths.settings, 'broken')
    code, _out, err = run_cli('repo', 'list')
    expect(code).to eq(1)
    expect(err).to include('not valid JSON')
  end
end
