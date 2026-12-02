# frozen_string_literal: true

require_relative '../spec_helper'
require_relative '../../gitbar_app/services/branches_cache'
require 'tmpdir'

RSpec.describe BranchesCache do
  let(:path) { File.join(Dir.mktmpdir, 'branches_cache.json') }

  before { stub_const('BranchesCache::PATH', path) }

  it 'computes branches on a miss and serves them from cache afterwards' do
    calls = 0
    2.times { expect(described_class.fetch(repo_name: 'a/b') { calls += 1; %w[x y] }).to eq(%w[x y]) }
    expect(calls).to eq(1)
  end

  it 'keeps repositories separate' do
    described_class.fetch(repo_name: 'a/b') { %w[x] }
    expect(described_class.fetch(repo_name: 'a/c') { %w[z] }).to eq(%w[z])
  end

  it 'recomputes once the entry is older than the TTL' do
    File.write(path, { 'a/b' => { 'fetched_at' => Time.now.to_i - BranchesCache::TTL - 1, 'branches' => %w[old] } }.to_json)
    expect(described_class.fetch(repo_name: 'a/b') { %w[new] }).to eq(%w[new])
  end

  it 'ignores a corrupted cache file' do
    File.write(path, 'not json')
    expect(described_class.fetch(repo_name: 'a/b') { %w[x] }).to eq(%w[x])
  end

  it 'does not cache a failure' do
    expect { described_class.fetch(repo_name: 'a/b') { raise 'boom' } }.to raise_error('boom')
    expect(described_class.fetch(repo_name: 'a/b') { %w[ok] }).to eq(%w[ok])
  end
end
