# frozen_string_literal: true

module Koi
  # Deletes records Koi no longer needs.
  class HousekeepingJob < ApplicationJob
    RETENTION = 30.days

    def perform
      Admin::Invitation.where(created_at: ...RETENTION.ago).delete_all

      admin_ids = delete_device_authorizations | delete_sessions
      recount(admin_ids)
    end

    private

    # @return [Array<Integer>] the admins whose device authorizations were deleted
    def delete_device_authorizations
      expired   = Admin::DeviceAuthorization.where(created_at: ...RETENTION.ago)
      admin_ids = expired.where.not(admin_user_id: nil).distinct.pluck(:admin_user_id)
      expired.delete_all
      admin_ids
    end

    # @return [Array<Integer>] the admins whose sessions were deleted
    def delete_sessions
      ended     = Admin::Session.idle.or(Admin::Session.where(admin_id: Admin::User.archived.select(:id)))
      admin_ids = ended.distinct.pluck(:admin_id)
      ended.delete_all
      admin_ids
    end

    def recount(admin_ids)
      Admin::User.unscoped do
        admin_ids.each { |id| Admin::User.reset_counters(id, :sessions, :device_authorizations) }
      end
    end
  end
end
