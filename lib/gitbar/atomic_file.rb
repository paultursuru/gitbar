# frozen_string_literal: true

require 'fileutils'

module Gitbar
  # xbar can run the plugin while a command rewrites a file: write to a temporary
  # file then rename it, so a reader never sees a half-written file.
  module AtomicFile
    module_function

    def write(path, content)
      FileUtils.mkdir_p(File.dirname(path))
      tmp = "#{path}.#{Process.pid}.#{Thread.current.object_id}.tmp"
      File.write(tmp, content)
      File.rename(tmp, path)
    ensure
      FileUtils.rm_f(tmp) if tmp
    end
  end
end
