# frozen_string_literal: true

module Koi
  # @deprecated use content_for(:header) with breadcrumb_list and actions_list
  #   from Koi::HeaderHelper instead, will be removed in Koi 6.0
  class HeaderComponent < ViewComponent::Base
    include HeaderHelper

    renders_many :actions, "LinkComponent"
    renders_many :breadcrumbs, "LinkComponent"

    def initialize(title:)
      super()

      Koi.deprecator.warn(
        "Koi::HeaderComponent is deprecated and will be removed in Koi 6.0, " \
        "use content_for(:header) with breadcrumb_list and actions_list instead",
      )

      @title = title
    end

    class LinkComponent < ViewComponent::Base
      def initialize(name, path, **options)
        super()

        @name    = name
        @path    = path
        @options = options
      end

      def call
        link_to @name, @path, **@options
      end
    end
  end
end
