# frozen_string_literal: true

module Gitbar
  # Something went wrong and the user can fix it: printed on stderr, exit code 1.
  class Error < StandardError; end

  # The command line was misused: printed on stderr with a hint, exit code 2.
  class UsageError < Error; end
end
