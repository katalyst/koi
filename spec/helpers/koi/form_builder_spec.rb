# frozen_string_literal: true

require "rails_helper"

RSpec.describe Koi::FormBuilder do
  subject(:builder) { described_class.new(:banner, Banner.new, helper, {}) }

  describe "#govuk_image_field" do
    it "posts direct uploads to Koi's authorised admin endpoint" do
      expect(builder.govuk_image_field(:image)).to have_css(
        "input[type=file][data-direct-upload-url='#{helper.main_app.admin_direct_uploads_url}']",
        visible: :all,
      )
    end

    it "uses the localised hint" do
      expect(builder.govuk_image_field(:image)).to have_css(".govuk-hint", text: "Displayed on the homepage")
    end

    it "falls back to the image size limit" do
      builder = described_class.new(:poster, Banner.new, helper, {})

      expect(builder.govuk_image_field(:image)).to have_css(".govuk-hint", text: "Must be less than")
    end
  end

  context "with a rich text attribute" do
    subject(:builder) { described_class.new(:announcement, Announcement.new, helper, {}) }

    describe "#lexxy_rich_textarea" do
      it "posts direct uploads to Koi's authorised admin endpoint" do
        expect(builder.lexxy_rich_textarea(:content)).to have_css(
          "lexxy-editor[data-direct-upload-url='#{helper.main_app.admin_direct_uploads_url}']",
          visible: :all,
        )
      end
    end

    describe "#trix_rich_textarea" do
      it "posts direct uploads to Koi's authorised admin endpoint" do
        expect(builder.trix_rich_textarea(:content)).to have_css(
          "trix-editor[data-direct-upload-url='#{helper.main_app.admin_direct_uploads_url}']",
          visible: :all,
        )
      end
    end
  end

  describe "deprecated admin helpers" do
    subject(:builder) { described_class.new(:banner, create(:banner), helper, {}) }

    before do
      allow(helper).to receive(:url_for).and_return("/admin/banners/1")
    end

    {
      admin_save:    "form.button",
      admin_delete:  "link_to_delete",
      admin_archive: "link_to_archive_or_delete",
      admin_discard: "link_to",
    }.each do |method, replacement|
      it "warns once that ##{method} is deprecated" do
        messages = koi_deprecations { builder.public_send(method) }

        expect(messages).to contain_exactly(a_string_including(method.to_s, replacement, "Koi 6.0"))
      end
    end
  end
end
