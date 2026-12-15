# frozen_string_literal: true

require "webauthn/fake_client"

module Koi
  module Test
    module RequestHelpers
      # Sign in by setting the signed cookie Koi sets on login.
      def sign_in_admin(admin = create(:admin_user))
        jar                           = ActionDispatch::TestRequest.create.cookie_jar
        jar.signed[:admin_session_id] = admin.sessions.create!.id
        cookies["admin_session_id"]   = jar[:admin_session_id]
        admin
      end

      # Sign out by removing the admin's session cookie
      def sign_out_admin
        cookies.delete("admin_session_id")
      end

      def admin_bearer_token_headers(admin = create(:admin_user))
        token = admin.device_authorizations.create!(attributes_for(:admin_device_authorization))
                  .generate_token_for(:api_access)
        { "Authorization" => "Bearer #{token}" }
      end

      def create_admin_credential(admin: create(:admin), nickname: "Passkey for #{self.class.description}")
        relying_party = WebAuthn.configuration.relying_party
        challenge     = Base64.urlsafe_encode64(SecureRandom.random_bytes(32))
        result        = current_authenticator.create(challenge:)

        response =
          WebAuthn::AuthenticatorAttestationResponse
            .new(
              attestation_object: Base64.urlsafe_decode64(result["response"]["attestationObject"]),
              client_data_json:   Base64.urlsafe_decode64(result["response"]["clientDataJSON"]),
              relying_party:,
            )

        admin.credentials.create!(
          external_id: Base64.urlsafe_encode64(response.credential.id, padding: false),
          nickname:,
          public_key:  Base64.urlsafe_encode64(response.credential.public_key, padding: false),
          sign_count:  0,
        )
      end

      def webauthn_response(*allowed_credentials)
        get new_admin_session_path

        challenge = session[:authentication_challenge]

        current_authenticator.get(challenge:, allow_credentials: allowed_credentials.pluck(:external_id).presence)
      end

      def webauthn_origin = root_url.chomp("/")

      private

      def current_authenticator
        return @current_authenticator if instance_variable_defined?(:@current_authenticator)

        WebAuthn.configuration.allowed_origins = [webauthn_origin]

        @current_authenticator = WebAuthn::FakeClient.new(webauthn_origin)
      end
    end
  end
end
