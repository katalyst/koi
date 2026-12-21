# frozen_string_literal: true

module Koi
  # Deletes records Koi no longer needs.
  class HousekeepingJob < ApplicationJob
    RETENTION = 30.days

    def perform
      Admin::DeviceAuthorization.where(created_at: ...RETENTION.ago).delete_all
      Admin::Invitation.where(created_at: ...RETENTION.ago).delete_all
    end
  end
end
