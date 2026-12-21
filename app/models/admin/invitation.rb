# frozen_string_literal: true

module Admin
  # An invitation link made for an admin. The link carries a signed token naming the invitation; whether it still
  # works is read from the record, so a caller can tell an expired, used or ended link from an unknown one.
  class Invitation < ApplicationRecord
    LIFETIME = 2.hours

    self.table_name = :admin_invitations

    belongs_to :admin_user,
               -> { with_archived },
               class_name: "Admin::User",
               inverse_of: :invitations

    belongs_to :created_by,
               -> { with_archived },
               class_name: "Admin::User",
               inverse_of: :sent_invitations,
               optional:   true

    attribute :expires_at, :datetime, default: -> { LIFETIME.from_now }

    generates_token_for(:sign_in)

    validates :expires_at, presence: true

    # @return [:usable, :consumed, :ended, :expired]
    def status
      if consumed?
        :consumed
      elsif ended?
        :ended
      elsif expired?
        :expired
      else
        :usable
      end
    end

    def usable?
      admin_user.can_sign_in? && status == :usable
    end

    def consumed?
      consumed_at.present?
    end

    # The admin has signed in some other way since the invitation was made.
    def ended?
      last_sign_in_at = admin_user.last_sign_in_at

      last_sign_in_at.present? && last_sign_in_at > created_at
    end

    def expired?
      expires_at <= Time.current
    end

    # Marks the invitation used, if it still works.
    #
    # @return [Boolean] whether the invitation was marked used
    def consume
      with_lock do
        usable? && update!(consumed_at: Time.current)
      end
    end
  end
end
