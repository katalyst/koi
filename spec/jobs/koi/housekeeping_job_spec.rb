# frozen_string_literal: true

require "rails_helper"

RSpec.describe Koi::HousekeepingJob do
  describe "#perform" do
    it "deletes device authorizations older than 30 days" do
      create(:admin_device_authorization, created_at: 31.days.ago)

      expect { described_class.perform_now }.to change(Admin::DeviceAuthorization, :count).by(-1)
    end

    it "retains device authorizations newer than 30 days" do
      create(:admin_device_authorization, created_at: 29.days.ago)

      expect { described_class.perform_now }.not_to change(Admin::DeviceAuthorization, :count)
    end

    it "deletes invitations older than 30 days" do
      create(:admin_invitation, created_at: 31.days.ago)

      expect { described_class.perform_now }.to change(Admin::Invitation, :count).by(-1)
    end

    it "retains invitations newer than 30 days" do
      create(:admin_invitation, created_at: 29.days.ago)

      expect { described_class.perform_now }.not_to change(Admin::Invitation, :count)
    end

    it "deletes sessions unused for more than 30 days" do
      create(:admin_session, updated_at: 31.days.ago)

      expect { described_class.perform_now }.to change(Admin::Session, :count).by(-1)
    end

    it "retains sessions used in the last 30 days" do
      create(:admin_session, updated_at: 29.days.ago)

      expect { described_class.perform_now }.not_to change(Admin::Session, :count)
    end

    it "deletes the sessions of archived admins" do
      session = create(:admin_session)
      session.admin.archive!

      expect { described_class.perform_now }.to change(Admin::Session, :count).by(-1)
    end

    it "keeps admins' session and device authorization counts", :aggregate_failures do
      admin = create(:admin_user)
      create(:admin_session, admin:, updated_at: 31.days.ago)
      create(:admin_session, admin:)
      create(:admin_device_authorization, :approved, admin_user: admin, created_at: 31.days.ago)

      described_class.perform_now

      expect(admin.reload.sessions_count).to eq(1)
      expect(admin.device_authorizations_count).to eq(0)
    end

    it "does not record deleted sessions as sign-outs" do
      admin = create(:admin_user)
      create(:admin_session, admin:, updated_at: 31.days.ago)

      expect { described_class.perform_now }.not_to(change { admin.reload.last_sign_out_at })
    end
  end
end
