# frozen_string_literal: true

module Test
  module Deprecations
    # Runs the block and returns the Koi deprecation messages it emitted.
    # Unlike stubbing Koi.deprecator.warn, this respects Koi.deprecator.silence.
    def koi_deprecations
      messages                = []
      behavior                = Koi.deprecator.behavior
      Koi.deprecator.behavior = ->(message, *) { messages << message }

      yield

      messages
    ensure
      Koi.deprecator.behavior = behavior
    end
  end
end

RSpec.configure do |config|
  config.include Test::Deprecations
end
