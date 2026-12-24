# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Gitbar::Commands::Repo do
  let(:view_json) { JSON.generate('nameWithOwner' => 'Owner/Name', 'defaultBranchRef' => { 'name' => 'trunk' }) }

  before do
    allow(Gitbar::Shell).to receive(:gh).and_return(gh_result(stdout: view_json))
    allow(Gitbar::Shell).to receive(:capture).and_return(gh_result(success: false))
  end

  it 'requires a known subcommand' do
    expect(run_cli('repo').first).to eq(2)
  end

  describe 'list' do
    it 'explains how to start when empty' do
      expect(run_cli('repo', 'list')[1]).to include('gitbar repo add')
    end

    it 'lists repositories in order, or as JSON' do
      write_settings('repositories' => [{ 'name' => 'a/b', 'default_branch' => 'main' }, { 'name' => 'c/d', 'default_branch' => 'dev', 'local_path' => '~/d' }])
      expect(run_cli('repo', 'list')[1].lines.map(&:strip)).to eq(['a/b  [main]', 'c/d  [dev]  ~/d'])
      expect(JSON.parse(run_cli('repo', 'list', '--json')[1]).map { |repo| repo['name'] }).to eq(%w[a/b c/d])
    end
  end

  describe 'add' do
    it 'checks the repository with gh and uses its canonical name and default branch' do
      code, out, = run_cli('repo', 'add', 'owner/name')
      expect(code).to eq(0)
      expect(out).to include('Added Owner/Name (trunk)')
      expect(Gitbar::Shell).to have_received(:gh).with('repo', 'view', 'owner/name', '--json', 'nameWithOwner,defaultBranchRef')
      expect(read_settings['repositories']).to eq([{ 'name' => 'Owner/Name', 'default_branch' => 'trunk' }])
    end

    it 'uses --branch and --path when given' do
      run_cli('repo', 'add', 'owner/name', '--branch', 'main', '--path', '~/code/name')
      expect(read_settings['repositories'].first).to include('default_branch' => 'main', 'local_path' => '~/code/name')
    end

    it 'saves a relative --path as an absolute one' do
      _code, out, = run_cli('repo', 'add', 'owner/name', '--path', '.')
      expected = Dir.pwd.sub(/\A#{Regexp.escape(Dir.home)}(?=\/|\z)/, '~')
      expect(read_settings['repositories'].first['local_path']).to eq(expected)
      expect(out).to include("at #{expected}")
    end

    it 'detects the local path from the current checkout' do
      allow(Gitbar::Shell).to receive(:capture).with('git', 'remote', 'get-url', 'origin').and_return(gh_result(stdout: "git@github.com:Owner/Name.git\n"))
      allow(Gitbar::Shell).to receive(:capture).with('git', 'rev-parse', '--show-toplevel').and_return(gh_result(stdout: "#{Dir.home}/code/name\n"))
      run_cli('repo', 'add', 'owner/name')
      expect(read_settings['repositories'].first['local_path']).to eq('~/code/name')
    end

    it 'does not use the current checkout when it belongs to another repository' do
      allow(Gitbar::Shell).to receive(:capture).with('git', 'remote', 'get-url', 'origin').and_return(gh_result(stdout: "https://github.com/other/repo.git\n"))
      run_cli('repo', 'add', 'owner/name')
      expect(read_settings['repositories'].first).not_to have_key('local_path')
    end

    it 'refuses a repository gh cannot see' do
      allow(Gitbar::Shell).to receive(:gh).and_return(gh_result(stderr: "GraphQL: Could not resolve to a Repository\n", success: false))
      code, _out, err = run_cli('repo', 'add', 'owner/missing')
      expect(code).to eq(1)
      expect(err).to include('Cannot access owner/missing', 'Could not resolve', '--no-check')
      expect(File).not_to exist(Gitbar::Paths.settings)
    end

    it 'refuses a duplicate without calling GitHub' do
      write_settings('repositories' => [{ 'name' => 'owner/name', 'default_branch' => 'main' }])
      code, _out, err = run_cli('repo', 'add', 'OWNER/NAME')
      expect(code).to eq(1)
      expect(err).to include('already tracked')
      expect(Gitbar::Shell).not_to have_received(:gh)
    end

    it 'skips the check with --no-check --branch, and requires the branch' do
      expect(run_cli('repo', 'add', 'a/b', '--no-check').first).to eq(2)
      expect(run_cli('repo', 'add', 'a/b', '--no-check', '--branch', 'main').first).to eq(0)
      expect(Gitbar::Shell).not_to have_received(:gh)
    end

    it 'rejects a malformed name' do
      expect(run_cli('repo', 'add', 'nope', '--no-check', '--branch', 'main').first).to eq(2)
      expect(run_cli('repo', 'add').first).to eq(2)
    end
  end

  describe 'remove and set' do
    before { write_settings('repositories' => [{ 'name' => 'a/b', 'default_branch' => 'main' }, { 'name' => 'c/d', 'default_branch' => 'main' }]) }

    it 'removes a repository' do
      expect(run_cli('repo', 'remove', 'A/B')[1]).to include('Removed a/b')
      expect(read_settings['repositories'].map { |repo| repo['name'] }).to eq(['c/d'])
    end

    it 'fails on an unknown repository' do
      expect(run_cli('repo', 'remove', 'x/y').first).to eq(1)
      expect(run_cli('repo', 'set', 'x/y', '--branch', 'dev').first).to eq(1)
    end

    it 'updates the branch and the path' do
      run_cli('repo', 'set', 'a/b', '--branch', 'develop', '--path', '~/ab')
      expect(read_settings['repositories'].first).to include('default_branch' => 'develop', 'local_path' => '~/ab')
    end

    it 'saves a relative path as an absolute one' do
      run_cli('repo', 'set', 'a/b', '--path', '../ab')
      expect(File.expand_path(read_settings['repositories'].first['local_path'])).to eq(File.expand_path('../ab'))
      expect(read_settings['repositories'].first['local_path']).to start_with('~/').or start_with('/')
    end

    it 'needs something to change' do
      expect(run_cli('repo', 'set', 'a/b').first).to eq(2)
    end
  end
end
