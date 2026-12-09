# frozen_string_literal: true

module Koi
  module ActionText
    # Records which editor wrote a rich text, Trix or Lexxy, and gives it to the
    # rich text's layout so that content is styled for the editor that wrote it.
    # Prepended to ActionText::RichText. Does nothing until the application has
    # run the migration that adds the format column.
    module RichText
      extend ActiveSupport::Concern

      prepended do
        before_save :record_format, if: :record_format?
      end

      # Renders the content in its layout, as Action Text does, with the format it was written in
      def to_s
        return "" if body.nil?

        body.render(layout:  "action_text/contents/content",
                    partial: body.to_partial_path,
                    formats: :html,
                    locals:  { content: body, format: self[:format] })
      end

      # The format the rich text will be saved with. Content changed since it
      # was loaded came from the editor in use; otherwise it keeps its format.
      def format_to_save
        record_format? ? Koi.action_text_editor.to_s : self[:format]
      end

      private

      # A copy sets its original's format, which is left as it is
      def record_format?
        has_attribute?(:format) &&
          (self[:format].nil? || (will_save_change_to_body? && !will_save_change_to_attribute?(:format)))
      end

      def record_format
        self[:format] = format_to_save
      end
    end
  end
end
