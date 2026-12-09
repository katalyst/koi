# frozen_string_literal: true

module Koi
  module ActionText
    # Katalyst Content copies a record's rich text when the record is
    # duplicated, e.g. for copy-on-write. The copy keeps the format its original
    # would be saved with, so unedited content keeps the editor that wrote it.
    # Prepended to Katalyst::Content::DuplicatesRichText::DupRichText.
    module DupRichText
      def apply(source, target)
        super

        rich_text = source.public_send("rich_text_#{name}")
        return unless rich_text&.has_attribute?(:format)

        target.public_send(name)[:format] = rich_text.format_to_save
      end
    end
  end
end
