# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Gitbar::Commands::Doctor do
  let(:bin) { File.join(Dir.home, 'bin', 'gitbar') }

  before do
    stub_const('Gitbar::Commands::Doctor::XBAR_LOCATIONS', ['~/Applications/xbar.app']) # never depend on this machine's xbar
    FileUtils.mkdir_p(File.dirname(bin))
    File.write(bin, '')
    File.chmod(0o755, bin)
    allow(Gitbar::Shim).to receive(:gitbar_bin).and_return(bin)
    allow(Gitbar::Shell).to receive(:gh).and_return(gh_result)
    allow(Gitbar::Shell).to receive(:gh).with('config', 'get', 'user', '-h', 'github.com').and_return(gh_result(stdout: "octocat\n"))
    FileUtils.mkdir_p(File.join(Dir.home, 'Applications', 'xbar.app'))
    write_settings('repositories' => [{ 'name' => 'a/b', 'default_branch' => 'main' }])
    run_cli('install')
  end

  it 'passes when everything is in place' do
    code, out, = run_cli('doctor')
    expect(code).to eq(0)
    expect(out).to include('✓ GitHub username: octocat', '✓ Plugin installed: gitbar.1m.sh', '✓ 1 repository tracked', 'Everything looks fine.')
    expect(out).not_to include('✗')
  end

  it 'fails and explains when gh is missing' do
    allow(Gitbar::Shell).to receive(:gh).with('--version').and_return(gh_result(success: false))
    code, out, = run_cli('doctor')
    expect(code).to eq(1)
    expect(out).to include('✗ GitHub CLI (gh) not found', 'brew install gh')
  end

  it 'fails when not logged in' do
    allow(Gitbar::Shell).to receive(:gh).with('auth', 'status').and_return(gh_result(success: false))
    code, out, = run_cli('doctor')
    expect(code).to eq(1)
    expect(out).to include('✗ Not logged in to GitHub', 'gh auth login')
  end

  it 'fails when the plugin is missing' do
    Gitbar::Shim.remove(dir: Gitbar::Paths.plugins_dir)
    code, out, = run_cli('doctor')
    expect(code).to eq(1)
    expect(out).to include('✗ GitBar plugin not installed in xbar')
  end

  it 'fails when the plugin points to a gitbar that no longer exists' do
    File.delete(bin)
    code, out, = run_cli('doctor')
    expect(code).to eq(1)
    expect(out).to include('which does not exist')
  end

  it 'flags the old plugin that would show up twice' do
    File.write(File.join(Gitbar::Paths.plugins_dir, 'gitbar.1m.rb'), '')
    code, out, = run_cli('doctor')
    expect(code).to eq(1)
    expect(out).to include('Old GitBar plugin still in xbar', 'gitbar install --yes')
  end

  it 'only warns about a missing xbar or an empty repository list' do
    FileUtils.rm_rf(File.join(Dir.home, 'Applications', 'xbar.app'))
    write_settings('repositories' => [])
    code, out, = run_cli('doctor')
    expect(code).to eq(0)
    expect(out).to include('! xbar not found', '! No repository tracked yet')
  end

  it 'reports invalid or unreadable settings' do
    write_settings('repositories' => [{ 'name' => 'bad' }])
    expect(run_cli('doctor')[1]).to include('✗ Settings:')
    Gitbar::AtomicFile.write(Gitbar::Paths.settings, 'broken')
    expect(run_cli('doctor')[1]).to include('✗ Settings unreadable')
  end
end
