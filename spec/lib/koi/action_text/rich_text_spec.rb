# frozen_string_literal: true

require "rails_helper"

RSpec.describe Koi::ActionText::RichText do
  let(:model) do
    stub_const("Note", Class.new(ApplicationRecord) do
      self.table_name = "url_rewrites"
      has_rich_text :notes
    end)
  end
  let!(:note) { model.find(create(:url_rewrite).id).tap { |note| note.update!(notes: "<div>Trix</div>") } }

  def rich_text = note.reload.rich_text_notes

  before do
    rich_text.update!(format: "trix")
    allow(Koi).to receive(:action_text_editor).and_return(:lexxy)
  end

  it { expect(rich_text.format).to eq("trix") }

  it "records the editor in use for changed content" do
    note.update!(notes: "<p>Lexxy</p>")
    expect(rich_text.format).to eq("lexxy")
  end

  it "keeps its format when saved without changes" do
    rich_text.update!(updated_at: 1.minute.from_now)
    expect(rich_text.format).to eq("trix")
  end

  it "records the editor in use for a rich text created without content" do
    expect(ActionText::RichText.create!(record: note, name: "empty").format).to eq("lexxy")
  end

  it { expect(rich_text.to_s).to include(%(class="trix-content")) }

  it "renders content not yet saved for the editor in use" do
    expect(ActionText::RichText.new(body: "<p>New</p>").to_s).to include(%(class="lexxy-content"))
  end
end
