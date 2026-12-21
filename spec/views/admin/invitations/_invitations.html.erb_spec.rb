# frozen_string_literal: true

require "rails_helper"

RSpec.describe "admin/invitations/_invitations" do
  before { view.extend(Katalyst::Tables::Frontend) }

  def admin_user
    @admin_user ||= create(:admin)
  end

  def render_invitations
    render(partial: "admin/invitations/invitations", locals: { admin_user: })
  end

  def rows
    Capybara.string(rendered).all("tbody tr")
  end

  it "lists the admin's invitation links, newest first" do
    create(:admin_invitation, admin_user:, created_by: create(:admin, name: "Older Sender"), created_at: 1.day.ago)
    create(:admin_invitation, admin_user:, created_by: create(:admin, name: "Newer Sender"))
    create(:admin_invitation, created_by: create(:admin, name: "Someone Else's Sender"))

    render_invitations

    expect(rows.map { |row| row.first("td").text.strip }).to eq(["Newer Sender", "Older Sender"])
  end

  it "says nobody is recorded for an invitation link made without a sender" do
    create(:admin_invitation, admin_user:, created_by: nil)

    render_invitations

    expect(rows.first).to have_css("td", text: "Not recorded")
  end

  it "says until when an invitation link works" do
    create(:admin_invitation, admin_user:, expires_at: Time.zone.local(2099, 12, 18, 12, 30))

    render_invitations

    expect(rows.first).to have_css("td", text: "Works until 18 December 2099, 12:30pm")
  end

  it "says when an invitation link was used" do
    create(:admin_invitation, admin_user:, consumed_at: Time.zone.local(2026, 12, 18, 10, 45))

    render_invitations

    expect(rows.first).to have_css("td", text: "Used 18 December 2026, 10:45am")
  end

  it "says an invitation link expired" do
    create(:admin_invitation, :expired, admin_user:)

    render_invitations

    expect(rows.first).to have_css("td", text: "Expired")
  end

  it "says an invitation link ended when the admin signed in another way" do
    create(:admin_invitation, admin_user:, created_at: 1.hour.ago)
    admin_user.update!(last_sign_in_at: 1.minute.ago)

    render_invitations

    expect(rows.first).to have_css("td", text: "Ended: signed in another way")
  end
end
