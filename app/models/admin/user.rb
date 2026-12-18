# frozen_string_literal: true

module Admin
  class User < ApplicationRecord
    include Koi::Model::Archivable

    def self.model_name
      ActiveModel::Name.new(self, nil, "AdminUser")
    end

    self.table_name = :admins

    normalizes :email, with: ->(e) { e.strip.downcase }

    validates :name, :email, presence: true
    validates :email, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }

    generates_token_for(:sign_in, expires_in: 30.minutes) { last_sign_in_at }

    has_many :credentials,
             class_name: "Admin::Credential",
             dependent:  :destroy,
             inverse_of: :admin
    has_many :device_authorizations,
             class_name: "Admin::DeviceAuthorization",
             dependent:  :destroy,
             inverse_of: :admin_user
    has_many :invitations,
             class_name: "Admin::Invitation",
             dependent:  :destroy,
             inverse_of: :admin_user
    has_many :sent_invitations,
             class_name:  "Admin::Invitation",
             dependent:   :nullify,
             foreign_key: :created_by_id,
             inverse_of:  :created_by
    has_many :sessions,
             class_name: "Admin::Session",
             dependent:  :destroy,
             inverse_of: :admin

    scope :alphabetical, -> { order(name: :asc) }

    if "PgSearch::Model".safe_constantize
      include PgSearch::Model

      pg_search_scope :admin_search, against: %i[email name], using: { tsearch: { prefix: true } }
    else
      scope :admin_search, ->(query) do
        where("email LIKE :query OR name LIKE :query", query: "%#{query}%")
      end
    end

    scope :has_passkey, ->(passkey) do
      if passkey
        where(id: Admin::Credential.select(:admin_id))
      else
        where.not(id: Admin::Credential.select(:admin_id))
      end
    end

    def passkey?
      credentials.any?
    end
    alias passkey passkey?

    def can_sign_in?
      !archived?
    end

    # Describe the last time the user signed in or out. For self-reflection, excludes the current session.
    #
    # @return [ActiveSupport::TimeWithZone, nil] the last time the user was active
    def last_active_at
      [last_sign_in_at, last_sign_out_at].compact.max
    end

    # Describe the last time the user signed in or out, excluding the current session (for self).
    #
    # @return [ActiveSupport::TimeWithZone, nil] the last time the user was active
    def previous_active_at(current_session = Koi::Current.session)
      [last_sign_out_at, sessions.where.not(id: current_session.id).maximum(:created_at)].compact.max
    end

    def to_s
      name
    end
  end
end
