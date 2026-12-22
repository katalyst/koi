# frozen_string_literal: true

module Admin
  class Credential < ApplicationRecord
    self.table_name = :admin_credentials

    belongs_to :admin, class_name: "Admin::User", inverse_of: :credentials
    alias_method :admin_user, :admin

    validates :external_id, :public_key, :nickname, :sign_count, presence: true
    validates :external_id, uniqueness: true
    validates :sign_count,
              numericality: { only_integer: true, greater_than_or_equal_to: 0 }

    # Options for the browser to sign in with a passkey. Store the challenge to pass to {.authenticate}.
    # @param relying_party [WebAuthn::RelyingParty] the site to sign in to
    def self.authentication_options(relying_party: Koi::Current.relying_party)
      relying_party.options_for_authentication
    end

    # Find the passkey that signed the given webauthn claim, and record its use.
    # @param relying_party [WebAuthn::RelyingParty] the site the passkey belongs to
    # @param challenge [String] stored challenge associated with sign in, session.delete(:authentication_challenge)
    # @param response [String] json-encoded response from webauthn authentication stimulus controller
    # @return [Admin::Credential, nil] the passkey, if the claim is valid
    def self.authenticate(challenge:, response:, relying_party: Koi::Current.relying_party)
      webauthn_credential, credential = verify_webauthn_claim(response) do |claim|
        relying_party.verify_authentication(claim, challenge) do |candidate|
          find_by!(external_id: candidate.id.to_s)
        end
      end

      return unless webauthn_credential && credential

      credential.update(sign_count: webauthn_credential.sign_count, updated_at: Time.current)
      credential
    end

    # Parse and verify a WebAuthn response.
    # Catches and logs errors that the gem and its dependencies throw on bad input.
    #
    # See https://github.com/cedarcode/webauthn-ruby/issues/497 for context on why this is necessary.
    #
    # @api private
    def self.verify_webauthn_claim(response)
      yield JSON.parse(response.to_s)
    rescue ActiveRecord::RecordNotFound
      false # missing credentials
    rescue ActiveRecord::ActiveRecordError
      raise # unexpected database error
    rescue StandardError => e
      Rails.logger.warn "Invalid webauthn claim (#{e.class}: #{e.message})"
      false
    end

    # Options for the browser to create this passkey. Store the challenge to pass to {#register}.
    # @param relying_party [WebAuthn::RelyingParty] the site the passkey belongs to
    def registration_options(relying_party: Koi::Current.relying_party)
      # Validating the admin would validate this passkey too, which isn't complete until it is registered.
      admin.update_column(:webauthn_id, WebAuthn.generate_user_id) unless admin.webauthn_id # rubocop:disable Rails/SkipsModelValidations

      relying_party.options_for_registration(
        user:                    {
          id:           admin.webauthn_id,
          name:         admin.email,
          display_name: admin.name,
        },
        exclude:                 admin.credentials.pluck(:external_id),

        # passkey must be discoverable, this is the default for most providers
        authenticator_selection: { resident_key: "required" },
      )
    end

    # Complete passkey registration by validating the given webauthn claim and saving the new passkey.
    # @param relying_party [WebAuthn::RelyingParty] the site the passkey belongs to
    # @param challenge [String] stored challenge associated with registration, session.delete(:registration_challenge)
    # @param response [String] json-encoded response from webauthn registration stimulus controller
    # @return [Boolean] whether the passkey was saved
    def register(challenge:, response:, relying_party: Koi::Current.relying_party)
      webauthn_credential = self.class.verify_webauthn_claim(response) do |claim|
        relying_party.verify_registration(claim, challenge)
      end

      return false unless webauthn_credential

      update(
        external_id: webauthn_credential.id,
        public_key:  webauthn_credential.public_key,
        sign_count:  webauthn_credential.sign_count,
      )
    end

    def to_s
      nickname
    end
  end
end
