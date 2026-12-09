# frozen_string_literal: true

module Koi
  module Header
    # @deprecated use content_for(:header) with breadcrumb_list and actions_list
    #   from Koi::HeaderHelper instead, will be removed in Koi 6.0
    class NewComponent < ViewComponent::Base
      attr_reader :model

      delegate :with_breadcrumb, :with_action, to: :@header

      def initialize(model:, title: nil)
        super()

        Koi.deprecator.warn(
          "Koi::Header::NewComponent is deprecated and will be removed in Koi 6.0, " \
          "use content_for(:header) with breadcrumb_list and actions_list instead",
        )

        @model  = model
        @title  = title

        # silence the nested header's warning so apps see one warning per use
        @header = Koi.deprecator.silence { HeaderComponent.new(title: self.title) }
      end

      def call
        render @header do |header|
          # render block, if any (delegating slots to header)
          content

          # add our breadcrumbs and actions
          add_index(header)
        end
      end

      def title
        @title || "New #{model.model_name.human.downcase}"
      end

      def add_index(header)
        header.with_breadcrumb(model.model_name.human.pluralize, url_for(action: :index))
      rescue ActionController::UrlGenerationError
        nil
      end
    end
  end
end
