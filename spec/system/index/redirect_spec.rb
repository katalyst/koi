# frozen_string_literal: true

require "rails_helper"

RSpec.describe "index/redirect" do
  let!(:announcement) { create(:announcement) }

  before { sign_in_admin }

  it "can redirect to index via turbo" do
    visit edit_admin_announcement_path(announcement)

    click_on "Archive"

    accept_confirm do
      click_on "Delete"
    end

    expect(page).to have_current_path(admin_announcements_path)
    expect(page).to have_css("a[href]", text: "New")
  end
end
