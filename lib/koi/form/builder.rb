# frozen_string_literal: true

module Koi
  module Form
    module Builder
      extend ActiveSupport::Concern

      # @api internal
      # @see GOVUKDesignSystemFormBuilder::Builder#govuk_document_field
      def govuk_document_field(attribute_name, hint: {}, **, &)
        if hint.is_a?(Hash) && !localised_hint?(attribute_name)
          max_size      = hint.fetch(:max_size, Koi.config.document_size_limit)
          hint[:text] ||= @template.t("helpers.hint.default.document",
                                      max_size: @template.number_to_human_size(max_size))
        end

        super
      end

      # @api internal
      # @see GOVUKDesignSystemFormBuilder::Builder#govuk_image_field
      def govuk_image_field(attribute_name, hint: {}, **, &)
        if hint.is_a?(Hash) && !localised_hint?(attribute_name)
          max_size      = hint.fetch(:max_size, Koi.config.image_size_limit)
          hint[:text] ||= @template.t("helpers.hint.default.image",
                                      max_size: @template.number_to_human_size(max_size))
        end

        super
      end

      using Katalyst::HtmlAttributes::HasHtmlAttributes

      # Use Koi's admin direct uploads URL.
      #
      # @api internal
      # @see Lexxy::FormBuilder#lexxy_rich_textarea
      def lexxy_rich_textarea(attribute_name, **attributes, &)
        attributes = {
          class: "lexxy-content",
          data:  { direct_upload_url: },
        }.merge_html(attributes)

        super
      end

      # Use Koi's admin direct uploads URL.
      #
      # @api internal
      # @see Koi::ActionText::FormBuilder#trix_rich_textarea
      def trix_rich_textarea(attribute_name, **attributes, &)
        attributes = {
          class: "trix-content",
          data:  { direct_upload_url: },
        }.merge_html(attributes)

        super
      end

      private

      # True when the GOV.UK form builder will find a hint in the locale files,
      # e.g. helpers.hint.banner.image, so Koi's size limit default doesn't
      # replace it.
      def localised_hint?(attribute_name)
        GOVUKDesignSystemFormBuilder::Elements::Hint.new(self, object_name, attribute_name).active?
      end

      def direct_upload_url
        if @template.respond_to?(:admin_direct_uploads_url)
          @template.admin_direct_uploads_url
        elsif @template.respond_to?(:main_app) && @template.main_app.respond_to?(:admin_direct_uploads_url)
          @template.main_app.admin_direct_uploads_url
        end
      end
    end
  end
end
