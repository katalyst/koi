# frozen_string_literal: true

require "rails_helper"

RSpec.describe "index/sorting" do
  before do
    sign_in_admin

    %i[first second third].map do |n|
      create(:announcement, name: n, title: n.to_s.titleize)
    end
  end

  it "supports sorting" do
    visit "/admin/announcements"

    expect(page).to have_css("tr:first-child", text: "first")

    click_on "Title"

    expect(page).to have_current_path("/admin/announcements?sort=title+asc")
    expect(page).to have_css("tr:first-child", text: "first")

    click_on "Title"

    expect(page).to have_current_path("/admin/announcements?sort=title+desc")
    expect(page).to have_css("tr:first-child", text: "third")
  end

  it "shows the default sort" do
    visit "/admin/announcements"

    expect(page).to have_css("thead th[data-sort='asc'] a[href$='name+desc']")
  end

  context "with a sort applied" do
    it "shows the sort" do
      visit "/admin/announcements?sort=title+asc"

      expect(page).to have_css("thead th[data-sort='asc'] a[href$='title+desc']")
    end
  end

  context "when a new filter is applied" do
    it "retains sorting" do
      visit "/admin/announcements?sort=title+asc"

      fill_in("Search", with: "first").click
      click_on "Apply"

      expect(page).to have_current_path("/admin/announcements?sort=title+asc&q=first")
    end
  end

  context "when paginating" do
    it "retains sorting" do
      create_list(:announcement, 25) # rubocop:disable FactoryBot/ExcessiveCreateList

      visit "/admin/announcements?sort=title+asc"

      click_on "Next"

      expect(page).to have_current_path("/admin/announcements?sort=title+asc&page=2")
    end
  end
end
