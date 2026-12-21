# frozen_string_literal: true

module Koi
  # Deletes records Koi no longer needs.
  class HousekeepingJob < ApplicationJob
    def perform
      Admin::DeviceAuthorization.where(created_at: ...7.days.ago).delete_all
    end
  end
end
