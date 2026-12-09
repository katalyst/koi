# frozen_string_literal: true

require "rails_helper"

RSpec.describe Koi::ActionText::DupRichText do
  let(:model) do
    stub_const("Note", Class.new(ApplicationRecord) do
      self.table_name = "url_rewrites"
      has_rich_text :notes
    end)
  end
  let!(:source) { model.find(create(:url_rewrite).id).tap { |note| note.update!(notes: "<div>Trix</div>") } }
  let(:target) { model.find(create(:url_rewrite).id) }

  def copy
    Katalyst::Content::DuplicatesRichText::DupRichText.new(:notes).apply(source, target)
    target.save!
    target.rich_text_notes.reload
  end

  before do
    source.rich_text_notes.update!(format: "trix")
    allow(Koi).to receive(:action_text_editor).and_return(:lexxy)
  end

  it { expect(copy.format).to eq("trix") }

  it "records the editor in use for a copy made with edited content" do
    source.notes = "<p>Lexxy</p>"
    expect(copy.format).to eq("lexxy")
  end
end
