# frozen_string_literal: true

require "rails_helper"

RSpec.describe "admin/invites" do
  include Koi::Test::SystemHelpers

  it "creates an invitation" do
    admin = create(:admin)

    visit "/admin/admin_users/new"
    sign_in_admin(admin)

    fill_in "Email", with: "john.doe@gmail.com"
    fill_in "Name", with: "John Doe"

    click_on "Create"

    click_on "Create an invitation link"

    expect(page).to have_css("input[type=text][value*='/admin/session/invitations/']")
    expect(page).to have_css("tbody tr", text: /#{admin.name}.*Works until/)
  end

  it "creates an invitation for yourself, from your profile" do
    admin = create(:admin)

    visit "/admin/profile"
    sign_in_admin(admin)

    click_on "Add a passkey on another device"

    expect(page).to have_css("input[type=text][value*='/admin/session/invitations/']")
    expect(page).to have_css("tbody tr", text: /#{admin.name}.*Works until/)
  end

  it "accepts an invitation by creating a passkey, and signs in with it" do
    admin      = create(:admin)
    invitation = create(:admin_invitation, admin_user: admin)

    visit admin_session_invitation_path(invitation.generate_token_for(:sign_in))
    create_authenticator

    expect(page).to have_text("Welcome, #{admin.name}")
    click_on "Create a passkey"

    expect(page).to have_current_path(new_admin_session_path)
    expect(page).to have_text("Your account is ready.")
    click_on "Sign in with a passkey"

    expect(page).to have_current_path("/admin/dashboard")
  end

  it "accepts an invitation without creating a passkey" do
    admin      = create(:admin)
    invitation = create(:admin_invitation, admin_user: admin)

    visit admin_session_invitation_path(invitation.generate_token_for(:sign_in))
    click_on "Sign in without creating a passkey"

    expect(page).to have_current_path("/admin/dashboard")
  end
end
