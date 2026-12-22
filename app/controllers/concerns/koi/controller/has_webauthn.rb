# frozen_string_literal: true

module Koi
  module Controller
    # The parts of passkey registration and sign in that need the request: the site's origin, the challenge held in
    # the session, and the browser's name. See Admin::Credential for the rest.
    module HasWebauthn
      extend ActiveSupport::Concern

      included do
        helper Helper

        before_action :set_webauthn_relying_party
      end

      module Helper
        def webauthn_authentication_options_value
          options = Admin::Credential.authentication_options

          session[:authentication_challenge] = options.challenge

          options
        end

        def webauthn_registration_options_value(credential)
          options = credential.registration_options

          session[:registration_challenge] = options.challenge

          options
        end
      end

      def webauthn_nickname
        user_agent = UserAgent.parse(request.user_agent)
        "#{user_agent.browser} (#{user_agent.platform})"
      end

      private

      def set_webauthn_relying_party
        Koi::Current.relying_party = WebAuthn::RelyingParty.new(
          name:            Koi.config.admin_name,
          allowed_origins: [request.base_url],
        )
      end
    end
  end
end
