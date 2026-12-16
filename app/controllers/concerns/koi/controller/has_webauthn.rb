# frozen_string_literal: true

module Koi
  module Controller
    module HasWebauthn
      extend ActiveSupport::Concern

      included do
        helper Helper
      end

      def webauthn_relying_party
        @webauthn_relying_party ||=
          WebAuthn::RelyingParty.new(
            name:            Koi.config.admin_name,
            allowed_origins: [request.base_url],
          )
      end

      module Helper
        def webauthn_authentication_options_value
          options = controller.webauthn_relying_party.options_for_authentication

          session[:authentication_challenge] = options.challenge

          options
        end

        def webauthn_registration_options_value
          user = Koi::Current.admin_user.tap do |u|
            u.update!(webauthn_id: WebAuthn.generate_user_id) unless u.webauthn_id
          end

          options = controller.webauthn_relying_party.options_for_registration(
            user:                    {
              id:           user.webauthn_id,
              name:         user.email,
              display_name: user.name,
            },
            exclude:                 user.credentials.pluck(:external_id),

            # passkey must be discoverable, this is the default for most providers
            authenticator_selection: { resident_key: "required" },
          )

          session[:registration_challenge] = options.challenge

          options
        end
      end

      def webauthn_authenticate!(response)
        challenge = session.delete(:authentication_challenge)

        webauthn_credential, stored_credential = verify_webauthn_claim(response) do |claim|
          webauthn_relying_party.verify_authentication(claim, challenge) do |credential|
            Admin::Credential.find_by!(external_id: credential.id.to_s)
          end
        end

        return unless webauthn_credential && stored_credential

        stored_credential.update(
          sign_count: webauthn_credential.sign_count,
          updated_at: DateTime.current,
        )

        stored_credential.admin
      end

      def webauthn_register!(response)
        challenge = session.delete(:registration_challenge)

        webauthn_credential = verify_webauthn_claim(response) do |claim|
          webauthn_relying_party.verify_registration(claim, challenge)
        end

        return unless webauthn_credential

        Koi::Current
          .admin_user
          .credentials
          .create_with(nickname:   webauthn_nickname,
                       public_key: webauthn_credential.public_key,
                       sign_count: webauthn_credential.sign_count)
          .create_or_find_by!(
            external_id: webauthn_credential.id,
          )
      end

      def webauthn_nickname
        user_agent = UserAgent.parse(request.user_agent)
        "#{user_agent.browser} (#{user_agent.platform})"
      end

      private

      # Parse and verify a WebAuthn response.
      # Catches and logs errors that the gem and its dependencies throw on bad input.
      #
      # See https://github.com/cedarcode/webauthn-ruby/issues/497 for context on why this is necessary.
      def verify_webauthn_claim(response)
        yield JSON.parse(response.to_s)
      rescue ActiveRecord::RecordNotFound
        false # missing credentials
      rescue ActiveRecord::ActiveRecordError
        raise # unexpected database error
      rescue StandardError => e
        Rails.logger.warn "Invalid webauthn claim (#{e.class}: #{e.message})"
        false
      end
    end
  end
end
