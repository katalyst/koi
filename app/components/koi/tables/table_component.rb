# frozen_string_literal: true

module Koi
  module Tables
    # @deprecated use Koi::TableComponent instead, will be removed in Koi 6.0
    class TableComponent < ::Koi::TableComponent
      def initialize(...)
        Koi.deprecator.warn(
          "Koi::Tables::TableComponent is deprecated and will be removed in Koi 6.0, use Koi::TableComponent instead",
        )

        super
      end
    end
  end
end
