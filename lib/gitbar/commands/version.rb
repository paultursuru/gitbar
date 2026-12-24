# frozen_string_literal: true

require_relative 'base'
require_relative '../version'

module Gitbar
  module Commands
    class Version < Base
      def call
        out.puts Gitbar::VERSION
        0
      end
    end
  end
end
