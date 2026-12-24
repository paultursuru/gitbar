# frozen_string_literal: true

require_relative 'spec_helper'

RSpec.describe Gitbar::Settings do
  describe '.load' do
    it 'returns defaults when the file does not exist' do
      settings = described_class.load
      expect(settings.refresh).to eq('1m')
      expect(settings.repositories).to eq([])
    end

    it 'reads an existing file, including the legacy format' do
      write_settings('repositories' => [{ 'name' => 'a/b', 'default_branch' => 'main', 'local_path' => '~/b' }])
      settings = described_class.load
      expect(settings.refresh).to eq('1m')
      expect(settings.find_repository('A/B')['local_path']).to eq('~/b')
    end

    it 'explains a corrupted file' do
      Gitbar::AtomicFile.write(Gitbar::Paths.settings, 'not json')
      expect { described_class.load }.to raise_error(Gitbar::Error, /not valid JSON/)
    end

    it 'refuses JSON that is not an object' do
      Gitbar::AtomicFile.write(Gitbar::Paths.settings, '[]')
      expect { described_class.load }.to raise_error(Gitbar::Error, /JSON object/)
    end
  end

  describe 'editing' do
    let(:settings) { described_class.new({}) }

    it 'adds, updates and removes repositories' do
      settings.add_repository(name: 'a/b', default_branch: 'main')
      settings.update_repository('a/b', default_branch: 'develop', local_path: '~/b')
      expect(settings.repositories).to eq([{ 'name' => 'a/b', 'default_branch' => 'develop', 'local_path' => '~/b' }])
      settings.remove_repository('a/b')
      expect(settings.repositories).to be_empty
    end

    it 'refuses duplicates (case-insensitive), bad names and unknown repositories' do
      settings.add_repository(name: 'a/b', default_branch: 'main')
      expect { settings.add_repository(name: 'A/B', default_branch: 'main') }.to raise_error(Gitbar::Error, /already tracked/)
      expect { settings.add_repository(name: 'nope', default_branch: 'main') }.to raise_error(Gitbar::UsageError, /owner\/name/)
      expect { settings.remove_repository('x/y') }.to raise_error(Gitbar::Error, /not tracked/)
    end

    it 'validates the refresh rate' do
      settings.refresh = '30s'
      expect(settings.refresh).to eq('30s')
      expect { settings.refresh = 'fast' }.to raise_error(Gitbar::UsageError)
    end
  end

  describe '#validate' do
    it 'is empty for good settings' do
      expect(described_class.new({ 'repositories' => [{ 'name' => 'a/b', 'default_branch' => 'main' }] }).validate).to eq([])
    end

    it 'reports every problem' do
      data = { 'refresh' => 'x', 'repositories' => [{ 'name' => 'bad' }, { 'name' => 'a/b' }, { 'name' => 'a/b', 'default_branch' => 'main' }, { 'name' => 'A/B', 'default_branch' => 'main' }] }
      errors = described_class.new(data).validate
      expect(errors.join("\n")).to include('refresh', 'owner/name', "missing 'default_branch'", 'listed twice')
    end

    it 'rejects a repositories value that is not a list' do
      expect(described_class.new({ 'repositories' => {} }).validate.join).to include('must be a list')
    end
  end

  describe '#save' do
    it 'writes pretty JSON and keeps unknown keys' do
      write_settings('repositories' => [], 'something_else' => 42)
      settings = described_class.load
      settings.refresh = '2m'
      settings.save
      expect(read_settings).to eq('refresh' => '2m', 'repositories' => [], 'something_else' => 42)
    end
  end
end
