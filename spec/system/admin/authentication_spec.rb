# frozen_string_literal: true

require "rails_helper"

RSpec.describe "admin/authentication" do
  include Koi::Test::SystemHelpers

  it "supports passkey login" do
    admin = create(:admin)

    visit new_admin_session_path

    create_admin_credential(admin:)

    click_button "Sign in with a passkey"

    expect(page).to have_button("Menu")
  end

  it "supports redirect after login" do
    admin = create(:admin)
    visit "/admin/admin_users"

    sign_in_admin(admin)

    expect(page).to have_current_path("/admin/admin_users")
  end
end
