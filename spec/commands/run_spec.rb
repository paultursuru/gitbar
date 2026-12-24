# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Gitbar::Commands::Run do
  before do
    allow(Setup).to receive(:gh_path).and_return('gh')
    allow(Setup).to receive(:fetch_username).and_return('test')
  end

  it 'explains how to start when no repository is tracked (without any network call)' do
    expect(Setup).not_to receive(:check_connection)
    code, out, = run_cli('run')
    expect(code).to eq(0)
    expect(out).to include('⚠️ GitBar', '---', 'gitbar repo add owner/name')
  end

  it 'shows a readable menu when the settings are broken, without breaking xbar parameters' do
    Gitbar::AtomicFile.write(Gitbar::Paths.settings, 'a | b')
    code, out, = run_cli('run')
    expect(code).to eq(0)
    expect(out).to include('cannot read its settings', 'gitbar config validate')
    expect(out.lines.drop(2).join).not_to include('|')
  end

  context 'with a tracked repository' do
    let(:service) do
      instance_double(GhService, fetch_pull_requests: [], fetch_status: { 'state' => 'success', 'statuses' => [] },
                                 fetch_check_runs: { 'check_runs' => [] }, fetch_branches_not_open_prs: [])
    end

    before do
      write_settings('repositories' => [{ 'name' => 'a/b', 'default_branch' => 'main' }])
      allow(GhService).to receive(:new).and_return(service)
      allow(BranchesCache).to receive(:fetch).and_yield
    end

    it 'prints the menu and persists it for offline mode' do
      allow(Setup).to receive(:check_connection).and_return(true)
      expect { expect(run_cli('run').first).to eq(0) }.to output(/a\/b/).to_stdout
      expect(File.read(Gitbar::Paths.view)).to include('a/b')
    end

    it 'falls back to the last persisted view when offline' do
      Gitbar::AtomicFile.write(Gitbar::Paths.view, JSON.generate([' 🟢 cached/repo | size=13']))
      allow(Setup).to receive(:check_connection).and_return(false)
      expect { run_cli('run') }.to output(/cached\/repo/).to_stdout
    end
  end
end
