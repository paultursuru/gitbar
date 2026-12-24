# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Gitbar::Commands::Install do
  let(:plugins) { Gitbar::Paths.plugins_dir }
  let(:shim) { File.join(plugins, 'gitbar.1m.sh') }

  before { allow(Gitbar::Shim).to receive(:gitbar_bin).and_return('/opt/homebrew/bin/gitbar') }

  it 'creates the config and an executable shim that calls gitbar run' do
    code, out, = run_cli('install')
    expect(code).to eq(0)
    expect(read_settings).to eq('refresh' => '1m', 'repositories' => [])
    expect(File.executable?(shim)).to be(true)
    expect(File.read(shim)).to start_with("#!/bin/bash\n").and include('<xbar.title>GitBar</xbar.title>').and end_with("exec /opt/homebrew/bin/gitbar run\n")
    expect(out).to include('gitbar repo add')
  end

  it 'quotes a path containing spaces' do
    allow(Gitbar::Shim).to receive(:gitbar_bin).and_return('/Users/some one/bin/gitbar')
    run_cli('install')
    expect(File.read(shim)).to end_with("exec /Users/some\\ one/bin/gitbar run\n")
  end

  it 'is idempotent and keeps the existing repositories' do
    write_settings('repositories' => [{ 'name' => 'a/b', 'default_branch' => 'main' }])
    2.times { expect(run_cli('install').first).to eq(0) }
    expect(read_settings['repositories'].size).to eq(1)
    expect(Dir.children(plugins)).to eq(['gitbar.1m.sh'])
  end

  it 'applies --refresh to the settings and to the plugin name, replacing the old one' do
    run_cli('install')
    run_cli('install', '--refresh', '30s')
    expect(read_settings['refresh']).to eq('30s')
    expect(Dir.children(plugins)).to eq(['gitbar.30s.sh'])
  end

  it 'rejects a bad refresh rate' do
    expect(run_cli('install', '--refresh', 'soon').first).to eq(2)
  end

  it 'accepts another plugins folder' do
    other = File.join(Dir.home, 'other-plugins')
    run_cli('install', '--plugins-dir', other)
    expect(File).to exist(File.join(other, 'gitbar.1m.sh'))
  end

  describe 'coming from the old copy_to_plugins.sh install' do
    before do
      FileUtils.mkdir_p(File.join(plugins, 'gitbar_app', 'config'))
      File.write(File.join(plugins, 'gitbar.1m.rb'), '#!/usr/bin/env ruby')
      File.write(File.join(plugins, 'gitbar_app', 'config', 'settings.json'), JSON.generate('repositories' => [{ 'name' => 'old/repo', 'default_branch' => 'master' }]))
    end

    it 'imports the old settings and removes the old plugin with --yes' do
      code, out, = run_cli('install', '--yes')
      expect(code).to eq(0)
      expect(read_settings['repositories']).to eq([{ 'name' => 'old/repo', 'default_branch' => 'master' }])
      expect(out).to include('Imported your settings')
      expect(Dir.children(plugins)).to eq(['gitbar.1m.sh'])
    end

    it 'asks first, and removes when the answer is yes' do
      tty = StringIO.new("y\n")
      allow(tty).to receive(:tty?).and_return(true)
      run_cli('install', input: tty)
      expect(Dir.children(plugins)).to eq(['gitbar.1m.sh'])
    end

    it 'leaves the old plugin in place when the answer is no, or when not interactive' do
      tty = StringIO.new("n\n")
      allow(tty).to receive(:tty?).and_return(true)
      run_cli('install', input: tty)
      expect(Dir.children(plugins)).to include('gitbar.1m.rb', 'gitbar_app')

      _code, out, = run_cli('install') # StringIO is not a tty
      expect(out).to include('Left in place')
      expect(Dir.children(plugins)).to include('gitbar.1m.rb', 'gitbar_app')
    end

    it 'does not overwrite settings that already exist' do
      write_settings('repositories' => [{ 'name' => 'new/one', 'default_branch' => 'main' }])
      run_cli('install', '--yes')
      expect(read_settings['repositories'].first['name']).to eq('new/one')
    end

    it 'survives a corrupted old settings file' do
      File.write(File.join(plugins, 'gitbar_app', 'config', 'settings.json'), 'nope')
      code, _out, err = run_cli('install', '--yes')
      expect(code).to eq(0)
      expect(err).to include('Could not import')
      expect(read_settings['repositories']).to eq([])
    end
  end
end

RSpec.describe Gitbar::Commands::Uninstall do
  before do
    allow(Gitbar::Shim).to receive(:gitbar_bin).and_return('/opt/homebrew/bin/gitbar')
    write_settings('repositories' => [])
    File.write(Gitbar::Paths.view, '[]')
    run_cli('install')
  end

  it 'removes the plugin and keeps the settings' do
    _code, out, = run_cli('uninstall')
    expect(out).to include('Removed')
    expect(Dir.children(Gitbar::Paths.plugins_dir)).to be_empty
    expect(File).to exist(Gitbar::Paths.settings)
  end

  it 'also deletes the settings and caches with --purge, but nothing else in the folder' do
    File.write(File.join(Gitbar::Paths.home, 'precious.txt'), 'keep me')
    run_cli('uninstall', '--purge')
    expect(Dir.children(Gitbar::Paths.home)).to eq(['precious.txt'])
  end

  it 'removes the folder when --purge leaves it empty' do
    run_cli('uninstall', '--purge')
    expect(Dir.exist?(Gitbar::Paths.home)).to be(false)
  end

  it 'is fine when nothing is installed' do
    run_cli('uninstall')
    expect(run_cli('uninstall')[1]).to include('No GitBar plugin found')
  end
end

RSpec.describe Gitbar::Shim do
  describe '.gitbar_bin' do
    it 'prefers the Homebrew prefix (stable across upgrades)' do
      bin = File.join(Dir.home, 'brew', 'bin', 'gitbar')
      FileUtils.mkdir_p(File.dirname(bin))
      File.write(bin, '')
      File.chmod(0o755, bin)
      allow(Gitbar::Shell).to receive(:capture).with('brew', '--prefix').and_return(gh_result(stdout: "#{File.join(Dir.home, 'brew')}\n"))
      expect(described_class.gitbar_bin).to eq(bin)
    end

    it 'falls back to the running executable when Homebrew is not there' do
      allow(Gitbar::Shell).to receive(:capture).with('brew', '--prefix').and_return(gh_result(success: false))
      allow(File).to receive(:executable?).and_return(false)
      expect(described_class.gitbar_bin).to eq(File.expand_path($PROGRAM_NAME))
    end
  end

  it 'finds the old install files' do
    FileUtils.mkdir_p(File.join(Gitbar::Paths.plugins_dir, 'gitbar_app'))
    File.write(File.join(Gitbar::Paths.plugins_dir, 'gitbar.1m.rb'), '')
    File.write(File.join(Gitbar::Paths.plugins_dir, 'other.1m.rb'), '')
    expect(described_class.legacy(dir: Gitbar::Paths.plugins_dir).map { |path| File.basename(path) }).to eq(%w[gitbar.1m.rb gitbar_app])
  end
end
