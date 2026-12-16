# frozen_string_literal: true

require "rails_helper"

RSpec.describe "index/table" do
  before { sign_in_admin }

  it "renders a table" do
    announcements = create_list(:announcement, 3)

    visit "/admin/announcements"

    expect(page).to have_css("td", text: announcements.first.title)
  end

  context "when there are no results" do
    it "shows a placeholder message" do
      visit "/admin/announcements"

      expect(page).to have_css("caption", text: "No announcements found.")
    end
  end
end
