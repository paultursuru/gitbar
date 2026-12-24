# frozen_string_literal: true

require_relative 'spec_helper'

RSpec.describe Gitbar::Paths do
  it 'defaults to ~/.config/gitbar' do
    ENV.delete('GITBAR_HOME')
    expect(described_class.home).to eq(File.join(Dir.home, '.config', 'gitbar'))
  end

  it 'can be moved with GITBAR_HOME' do
    ENV['GITBAR_HOME'] = '/somewhere/else'
    expect(described_class.settings).to eq('/somewhere/else/settings.json')
    expect(described_class.view).to eq('/somewhere/else/view.json')
    expect(described_class.branches_cache).to eq('/somewhere/else/branches_cache.json')
  end

  it 'defaults to the xbar plugins folder' do
    ENV.delete('GITBAR_PLUGINS_DIR')
    expect(described_class.plugins_dir).to eq(File.join(Dir.home, 'Library', 'Application Support', 'xbar', 'plugins'))
  end
end

RSpec.describe Gitbar::AtomicFile do
  it 'creates missing folders and leaves no temporary file behind' do
    path = File.join(Gitbar::Paths.home, 'deep', 'file.json')
    described_class.write(path, '{}')
    expect(File.read(path)).to eq('{}')
    expect(Dir.children(File.dirname(path))).to eq(['file.json'])
  end
end
