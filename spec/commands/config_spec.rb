# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Gitbar::Commands::Config do
  before { write_settings('refresh' => '2m', 'repositories' => [{ 'name' => 'a/b', 'default_branch' => 'main', 'local_path' => '~/b' }]) }

  it 'requires a known subcommand' do
    expect(run_cli('config').first).to eq(2)
    expect(run_cli('config', 'bogus').first).to eq(2)
  end

  describe 'show' do
    it 'lists the settings' do
      code, out, = run_cli('config', 'show')
      expect(code).to eq(0)
      expect(out).to include('Refresh: 2m', 'Repositories (1)', 'a/b  [main]  ~/b')
    end

    it 'prints JSON on demand' do
      _code, out, = run_cli('config', 'show', '--json')
      expect(JSON.parse(out)['refresh']).to eq('2m')
    end

    it 'works before anything is configured' do
      File.delete(Gitbar::Paths.settings)
      _code, out, = run_cli('config', 'show')
      expect(out).to include('not created yet', 'Repositories (0)')
    end
  end

  it 'path prints the config folder' do
    expect(run_cli('config', 'path')).to eq([0, "#{Gitbar::Paths.home}\n", ''])
  end

  describe 'edit' do
    it 'fails clearly without an editor' do
      code, _out, err = run_cli('config', 'edit')
      expect(code).to eq(1)
      expect(err).to include('$EDITOR')
    end

    it 'opens the settings file in the editor, with its arguments' do
      ENV['EDITOR'] = 'code -w'
      expect(Gitbar::Shell).to receive(:interactive).with('code', '-w', Gitbar::Paths.settings).and_return(true)
      expect(run_cli('config', 'edit').first).to eq(0)
    end

    it 'creates the file first when it does not exist' do
      File.delete(Gitbar::Paths.settings)
      ENV['EDITOR'] = 'nano'
      allow(Gitbar::Shell).to receive(:interactive).and_return(true)
      run_cli('config', 'edit')
      expect(File).to exist(Gitbar::Paths.settings)
    end
  end

  describe 'validate' do
    it 'is happy with valid settings' do
      code, out, = run_cli('config', 'validate')
      expect(code).to eq(0)
      expect(out).to include('is valid', 'local_path ~/b does not exist') # a warning, not an error
    end

    it 'fails with a list of problems' do
      write_settings('repositories' => [{ 'name' => 'bad' }])
      code, _out, err = run_cli('config', 'validate')
      expect(code).to eq(1)
      expect(err).to include('owner/name')
    end
  end

  describe 'set refresh' do
    it 'saves the value and renames the installed plugin' do
      FileUtils.mkdir_p(Gitbar::Paths.plugins_dir)
      File.write(File.join(Gitbar::Paths.plugins_dir, 'gitbar.2m.sh'), '#!/bin/bash')
      code, out, = run_cli('config', 'set', 'refresh', '30s')
      expect(code).to eq(0)
      expect(out).to include('gitbar.30s.sh')
      expect(read_settings['refresh']).to eq('30s')
      expect(Dir.children(Gitbar::Paths.plugins_dir)).to eq(['gitbar.30s.sh'])
    end

    it 'tells when the plugin is not installed' do
      _code, out, = run_cli('config', 'set', 'refresh', '30s')
      expect(out).to include('gitbar install')
    end

    it 'rejects a bad value and an unknown key' do
      expect(run_cli('config', 'set', 'refresh', 'soon').first).to eq(2)
      expect(run_cli('config', 'set', 'colour', 'red').first).to eq(2)
      expect(run_cli('config', 'set', 'refresh').first).to eq(2)
      expect(read_settings['refresh']).to eq('2m')
    end
  end
end
