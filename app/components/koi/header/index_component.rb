# frozen_string_literal: true

module Koi
  module Header
    # @deprecated use content_for(:header) with breadcrumb_list and actions_list
    #   from Koi::HeaderHelper instead, will be removed in Koi 6.0
    class IndexComponent < ViewComponent::Base
      attr_reader :model

      delegate :with_breadcrumb, :with_action, to: :@header

      def initialize(model:, title: model.model_name.human.pluralize)
        super()

        Koi.deprecator.warn(
          "Koi::Header::IndexComponent is deprecated and will be removed in Koi 6.0, " \
          "use content_for(:header) with breadcrumb_list and actions_list instead",
        )

        # silence the nested header's warning so apps see one warning per use
        @header = Koi.deprecator.silence { HeaderComponent.new(title:) }
        @model  = model
        @title  = title
      end

      def call
        render @header.with_content(content || "")
      end
    end
  end
end
