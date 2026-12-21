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
  end
end
