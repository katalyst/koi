# frozen_string_literal: true

module Koi
  module Header
    # @deprecated use content_for(:header) with breadcrumb_list and actions_list
    #   from Koi::HeaderHelper instead, will be removed in Koi 6.0
    class EditComponent < ViewComponent::Base
      attr_reader :model, :resource

      delegate :with_breadcrumb, :with_action, to: :@header

      def initialize(resource:, title: nil)
        super()

        Koi.deprecator.warn(
          "Koi::Header::EditComponent is deprecated and will be removed in Koi 6.0, " \
          "use content_for(:header) with breadcrumb_list and actions_list instead",
        )

        @resource = resource
        @title    = title

        # silence the nested header's warning so apps see one warning per use
        @header = Koi.deprecator.silence { HeaderComponent.new(title: self.title) }
      end

      def call
        render @header do |header|
          # capture nested component
          @header = header

          # render block, if any (delegating slots to header)
          content

          # add our breadcrumbs and actions
          add_index(header)
          add_show(header)
        end
      end

      def title
        @title || "Edit #{resource.model_name.human.downcase}"
      end

      def resource_title
        title = Koi.config.resource_name_candidates.reduce(nil) do |name, key|
          name || (resource.public_send(key) if resource.respond_to?(key))
        end

        title.presence || resource.model_name.human
      end

      def add_index(header)
        header.with_breadcrumb(resource.model_name.human.pluralize, url_for(action: :index))
      rescue ActionController::UrlGenerationError
        nil
      end

      def add_show(header)
        header.with_breadcrumb(resource_title, url_for(action: :show))
      rescue ActionController::UrlGenerationError
        nil
      end
    end
  end
end
