# frozen_string_literal: true

module Koi
  module Test
    module ViewHelpers
      def default_table_component(component = nil)
        if component
          @table_component = component
        else
          @table_component || Koi::TableComponent
        end
      end

      def default_table_query_component(component = nil)
        if component
          @table_query_component = component
        else
          @table_query_component || Koi::TableQueryComponent
        end
      end

      def default_summary_table_component(component = nil)
        if component
          @summary_table_component = component
        else
          @summary_table_component || Koi::SummaryTableComponent
        end
      end
    end
  end
end
