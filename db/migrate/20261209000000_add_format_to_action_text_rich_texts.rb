# frozen_string_literal: true

# Records which editor wrote each rich text, Trix or Lexxy, so that content can
# be styled for the editor that wrote it. Everything written so far came from Trix.
class AddFormatToActionTextRichTexts < ActiveRecord::Migration[8.0]
  def up
    add_column :action_text_rich_texts, :format, :string

    execute(<<~SQL.squish)
      UPDATE action_text_rich_texts SET format = 'trix'
    SQL

    change_column_null :action_text_rich_texts, :format, false
  end

  def down
    remove_column :action_text_rich_texts, :format
  end
end
