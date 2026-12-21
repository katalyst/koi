# frozen_string_literal: true

require "rails_helper"

RSpec.describe Koi::HousekeepingJob do
  describe "#perform" do
    it "deletes device authorizations older than 7 days" do
      create(:admin_device_authorization, created_at: 8.days.ago)

      expect { described_class.perform_now }.to change(Admin::DeviceAuthorization, :count).by(-1)
    end

    it "retains device authorizations newer than 7 days" do
      create(:admin_device_authorization, created_at: 6.days.ago)

      expect { described_class.perform_now }.not_to change(Admin::DeviceAuthorization, :count)
    end
  end
end
