# frozen_string_literal: true

module Admin
  class Session < ApplicationRecord
    self.table_name = :admin_sessions

    belongs_to :admin,
               class_name:    "Admin::User",
               counter_cache: true,
               inverse_of:    :sessions

    # A session unused for longer than this no longer signs its admin in.
    IDLE_TIMEOUT = 30.days
    # How often a session in use records that it was used, in updated_at.
    USE_INTERVAL = 1.hour

    scope :active, -> { where(updated_at: IDLE_TIMEOUT.ago..) }
    scope :idle, -> { where(updated_at: ...IDLE_TIMEOUT.ago) }

    after_create_commit :record_sign_in!
    after_destroy_commit :record_sign_out!

    # @return [Admin::Session, nil] the active session with this id, recorded as used
    def self.resume(id)
      active.find_by(id:)&.tap(&:record_use!)
    end

    def record_use!
      touch if updated_at < USE_INTERVAL.ago # rubocop:disable Rails/SkipsModelValidations
    end

    private

    def record_sign_in!
      admin.update!(
        last_sign_in_at: created_at,
        last_sign_in_ip: ip_address,
        sign_in_count:   admin.sign_in_count + 1,
      )
    end

    def record_sign_out!
      return if admin.destroyed?

      admin.update!(last_sign_out_at: Time.current)
    rescue ActiveRecord::RecordNotFound
      nil
    end
  end
end
