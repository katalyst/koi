# frozen_string_literal: true

module Koi
  class Current < ActiveSupport::CurrentAttributes
    # @return [Admin::DeviceAuthorization, nil]
    attribute :device_authorization

    # @return [Admin::Session, nil]
    attribute :session

    # @return [WebAuthn::RelyingParty, nil] this site, as passkeys know it. Set by Koi::Controller::HasWebauthn.
    attribute :relying_party

    # @return [Admin::User, Admin::Role, nil]
    def actor
      device_authorization&.actor || session&.admin
    end

    # @return [Koi::Identity::Principal, nil]
    def principal
      device_authorization&.principal
    end

    # @return [Admin::User, nil]
    def admin_user
      device_authorization&.admin_user || session&.admin
    end
  end
end
