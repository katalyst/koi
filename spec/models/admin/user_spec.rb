# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::User do
  include ActiveSupport::Testing::TimeHelpers

  subject!(:admin) { create(:admin) }

  let!(:archived) { create(:admin, archived: true) }

  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_presence_of(:email) }

  it { is_expected.to have_many(:credentials).class_name("Admin::Credential").dependent(:destroy) }
  it { is_expected.to have_many(:device_authorizations).class_name("Admin::DeviceAuthorization").dependent(:destroy) }
  it { is_expected.to have_many(:sessions).class_name("Admin::Session").dependent(:destroy) }
  it { is_expected.to have_many(:invitations).class_name("Admin::Invitation").dependent(:destroy) }
  it { is_expected.to have_many(:sent_invitations).with_foreign_key(:created_by_id).dependent(:nullify) }

  it { is_expected.to allow_values("a@b.com").for(:email) }
  it { is_expected.not_to allow_values("@b.com", "fail").for(:email) }

  it "normalizes email" do
    admin.email = " ADMIN@EXAMPLE.COM "

    expect(admin.email).to eq("admin@example.com")
  end

  describe "#admin_search" do
    it { expect(described_class.admin_search(admin.name)).to include(admin) }
    it { expect(described_class.admin_search(admin.email)).to include(admin) }
  end

  describe ".all" do
    it { expect(described_class.all).to contain_exactly(admin) }
  end

  describe ".not_archived" do
    it { expect(described_class.not_archived).to contain_exactly(admin) }
  end

  describe ".with_archived" do
    it { expect(described_class.with_archived).to contain_exactly(admin, archived) }
  end

  describe ".archived" do
    it { expect(described_class.archived).to contain_exactly(archived) }
  end

  describe "#can_sign_in?" do
    it "is true for an active admin" do
      expect(admin.can_sign_in?).to be(true)
    end

    it "is false for an archived admin" do
      expect(archived.can_sign_in?).to be(false)
    end
  end

  describe "#last_active_at" do
    it "returns the most recent active session" do
      travel_to(2.days.ago.at_noon) { admin.sessions.create!(ip_address: "1.2.3.4", user_agent: "Mozilla") }
      expect(admin.last_active_at).to eq(2.days.ago.at_noon)
    end

    it "returns the most recent log out if no active sessions" do
      travel_to(2.days.ago.at_noon) { admin.sessions.create!(ip_address: "1.2.3.4", user_agent: "Mozilla") }
      travel_to(1.day.ago.at_noon) { admin.sessions.destroy_all }
      expect(admin.last_active_at).to eq(1.day.ago.at_noon)
    end
  end

  describe "#previous_active_at" do
    it "excludes current session" do
      Koi::Current.session = admin.sessions.create!(ip_address: "1.2.3.4", user_agent: "Mozilla")
      expect(admin.previous_active_at).to be_nil
    end
  end
end
