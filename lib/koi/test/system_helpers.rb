# frozen_string_literal: true

module Koi
  module Test
    module SystemHelpers
      # Signs in by enrolling a passkey and logging in with it.
      def sign_in_admin(admin = create(:admin_user))
        unless page.has_button?("Sign in with a passkey", wait: 0)
          visit new_admin_session_path
        end

        create_admin_credential_for_browser(admin)

        click_button "Sign in with a passkey"

        expect(page).to have_button("Menu")

        admin
      end

      def sign_out_admin
        click_button "Menu"
        click_link "Log out"

        expect(page).to have_current_path(new_admin_session_path)
      end

      # Gives the browser a passkey for admin, ready for "Sign in with a passkey"
      # @param [Admin::User] admin
      def create_admin_credential_for_browser(admin)
        private_key   = OpenSSL::PKey::EC.generate("prime256v1")
        public_key    = COSE::Key::EC2.from_pkey(private_key).tap { |key| key.alg = -7 } # ES256
        credential_id = SecureRandom.random_bytes(16)

        add_webauthn_credential_to_browser(credential_id:, private_key:)

        admin.credentials.create!(
          external_id: Base64.urlsafe_encode64(credential_id, padding: false),
          nickname:    "Virtual authenticator",
          public_key:  Base64.urlsafe_encode64(public_key.serialize, padding: false),
          sign_count:  0,
        )
      end

      def webauthn_host
        host = URI(Capybara.app_host.to_s).host

        # WebAuthn rejects IP addresses
        if host.nil? || host.match?(/\A[\d.]+\z/) || host.start_with?("[")
          raise "Passkeys need a hostname, Capybara.app_host is #{Capybara.app_host.inspect}"
        end

        host
      end

      private

      # Returns a virtual authenticator for the current page.
      def current_authenticator
        return @current_authenticator if instance_variable_defined?(:@current_authenticator)

        # WebAuthn rejects IP addresses as relying party ids, and passkeys are added for localhost
        unless URI(page.current_url).host == webauthn_host
          raise "Passkeys can only be enrolled on #{webauthn_host}, the current URL is #{page.current_url}. " \
                "Visit a #{webauthn_host} URL first, or set Capybara.app_host = \"http://localhost\"."
        end

        current_page           = page.driver.browser.page
        current_page.command("WebAuthn.enable")

        @current_authenticator = current_page.command("WebAuthn.addVirtualAuthenticator",
                                                      options: {
                                                        protocol:                    "ctap2",
                                                        transport:                   "internal",
                                                        hasResidentKey:              true,
                                                        hasUserVerification:         true,
                                                        isUserVerified:              true,
                                                        automaticPresenceSimulation: true,
                                                      })
      end
      alias_method :create_authenticator, :current_authenticator

      # Adds an admin credential to the current virtual authenticator.
      # @param [String] credential_id as raw bytes
      # @param [OpenSSL::PKey::EC] private_key
      def add_webauthn_credential_to_browser(credential_id:, private_key:, authenticator: current_authenticator)
        page.driver.current_page.command("WebAuthn.addCredential",
                                         authenticatorId: authenticator["authenticatorId"],
                                         credential:      {
                                           credentialId:         Base64.strict_encode64(credential_id),
                                           isResidentCredential: true,
                                           rpId:                 webauthn_host,
                                           privateKey:           Base64.strict_encode64(private_key.private_to_der),
                                           userHandle:           Base64.strict_encode64(SecureRandom.random_bytes(16)),
                                           signCount:            0,
                                         })
      end
    end
  end
end
