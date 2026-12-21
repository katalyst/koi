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

  it "can accept an invitation" do
    admin = create(:admin)
    token = create(:admin_invitation, admin_user: admin).generate_token_for(:sign_in)

    visit "admin/session/invitations/#{token}"

    expect(page).to have_text(/Welcome, #{admin.name}/)

    click_on "Sign in"

    expect(page).to have_current_path(new_admin_profile_credential_path)
  end

  it "accepts an invitation, creates a passkey, and signs back in with it" do
    admin = create(:admin)
    token = create(:admin_invitation, admin_user: admin).generate_token_for(:sign_in)

    visit admin_session_invitation_path(token)
    create_authenticator

    expect(page).to have_text("Welcome, #{admin.name}")
    click_on "Sign in"

    expect(page).to have_css("h1", text: "Create a passkey")
    click_on "Next"

    expect(page).to have_current_path("/admin/dashboard")
    expect(admin.credentials.count).to eq(1)

    click_on "Menu"
    click_on "Log out"

    expect(page).to have_current_path("/admin/session/new")
    click_on "Sign in with a passkey"

    expect(page).to have_current_path("/admin/dashboard")
  end
end
