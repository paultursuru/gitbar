# frozen_string_literal: true

require_relative 'spec_helper'

RSpec.describe Setup do
  describe '.check_connection' do
    it 'is true when github.com accepts a connection' do
      allow(Socket).to receive(:tcp).with('github.com', 443, connect_timeout: 3)
      expect(described_class.check_connection).to be(true)
    end

    it 'is false, with a message for the menu header, when offline' do
      allow(Socket).to receive(:tcp).and_raise(SocketError)
      expect { expect(described_class.check_connection).to be(false) }.to output(/No connection to GitHub/).to_stdout
    end

    it 'is false when the connection times out' do
      allow(Socket).to receive(:tcp).and_raise(Errno::ETIMEDOUT)
      expect { expect(described_class.check_connection).to be(false) }.to output(/No connection/).to_stdout
    end
  end

  describe '.load_full_view_array' do
    it 'creates an empty view the first time' do
      expect(described_class.load_full_view_array).to eq([])
      expect(File.read(Gitbar::Paths.view)).to eq('[]')
    end

    it 'ignores a corrupted view file' do
      Gitbar::AtomicFile.write(Gitbar::Paths.view, 'broken')
      expect(described_class.load_full_view_array).to eq([])
    end
  end
end
