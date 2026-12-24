# frozen_string_literal: true

require 'optparse'
require_relative '../errors'

module Gitbar
  module Commands
    # Shared plumbing of every command: output streams and option parsing.
    class Base
      def initialize(args, out: $stdout, err: $stderr, input: $stdin)
        @args = args.dup
        @out = out
        @err = err
        @input = input
      end

      # Returns the exit code.
      def call
        raise NotImplementedError
      end

      private

      attr_reader :args, :out, :err, :input

      # Parses the options of `args` in place and returns the options hash.
      def parse_options(banner)
        options = {}
        parser = OptionParser.new
        parser.banner = "Usage: #{banner}"
        yield(parser, options) if block_given?
        parser.parse!(args)
        options
      rescue OptionParser::ParseError => e
        raise UsageError, "#{e.message}\n#{parser}"
      end

      def usage!(message)
        raise UsageError, message
      end

      def abbreviate_home(path)
        path.to_s.sub(/\A#{Regexp.escape(Dir.home)}(?=\/|\z)/, '~')
      end
    end
  end
end
