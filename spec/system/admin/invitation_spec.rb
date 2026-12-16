# frozen_string_literal: true

require "rails_helper"

RSpec.describe "admin/invites" do
  include Koi::Test::SystemHelpers

  it "creates an invitation" do
    admin = create(:admin)
    visit "/admin/admin_users/new"

    fill_in "Email", with: admin.email
    click_on "Next"

    fill_in "Password", with: admin.password
    click_on "Next"

    fill_in "Token", with: admin.otp.now
    click_on "Next"

    fill_in "Email", with: "john.doe@gmail.com"
    fill_in "Name", with: "John Doe"

    click_on "Create"

    click_on "Generate login link"

    expect(page).to have_css("input[type=text][value*=token]")
  end

  it "can accept an invitation" do
    admin = create(:admin, password: "")
    token = admin.generate_token_for(:password_reset)

    visit "admin/session/tokens/#{token}"

    expect(page).to have_text(/Welcome, #{admin.name}/)

    click_on "Sign in"

    expect(page).to have_current_path(new_admin_profile_credential_path)
  end

  it "accepts an invitation, creates a passkey, and signs back in with it" do
    admin = create(:admin, password: "")
    token = admin.generate_token_for(:password_reset)

    visit admin_session_token_path(token)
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
