# frozen_string_literal: true

require "rails_helper"
require "webauthn/fake_client"

# Responses from the browser are passed straight to the webauthn gem, which raises all sorts of errors on bad
# input. The contract: a well-formed response authenticates or registers; anything else returns a falsey value
# rather than raising. Verification itself is the gem's job and isn't tested here.
RSpec.describe Koi::Controller::HasWebauthn do
  subject(:controller) do
    Admin::SessionsController.new.tap do |controller|
      controller.set_request!(ActionDispatch::TestRequest.create.tap do |r|
        r.session = ActionController::TestSession.new
      end)
    end
  end

  let(:admin) { create(:admin) }
  let(:client) { WebAuthn::FakeClient.new(controller.request.base_url) }

  shared_examples "rejects malformed responses" do
    {
      "nil"                  => nil,
      "a blank string"       => "",
      "a non-JSON string"    => "not json",
      "a JSON array"         => "[]",
      "a JSON string"        => '"text"',
      "an empty JSON object" => "{}",
    }.each do |description, value|
      it "rejects #{description}" do
        expect(action(value)).to be_falsey
      end
    end

    it "rejects a response with fields of the wrong type" do
      response = valid_response.deep_merge("response" => { "clientDataJSON" => {} })
      expect(action(response.to_json)).to be_falsey
    end
  end

  describe "#webauthn_authenticate!" do
    let(:credential) { register_credential }

    def register_credential
      result   = client.create(challenge: Base64.urlsafe_encode64(SecureRandom.random_bytes(32)))
      response = WebAuthn::AuthenticatorAttestationResponse.new(
        attestation_object: Base64.urlsafe_decode64(result["response"]["attestationObject"]),
        client_data_json:   Base64.urlsafe_decode64(result["response"]["clientDataJSON"]),
        relying_party:      controller.webauthn_relying_party,
      )

      admin.credentials.create!(
        external_id: Base64.urlsafe_encode64(response.credential.id, padding: false),
        nickname:    "My key",
        public_key:  Base64.urlsafe_encode64(response.credential.public_key, padding: false),
        sign_count:  0,
      )
    end

    def valid_response
      challenge = controller.webauthn_relying_party.options_for_authentication.challenge
      controller.session[:authentication_challenge] = challenge
      client.get(challenge:, allow_credentials: [credential.external_id])
    end

    def action(response)
      controller.webauthn_authenticate!(response)
    end

    it "returns the admin for a valid response" do
      expect(action(valid_response.to_json)).to eq(admin)
    end

    it "rejects an unknown credential" do
      response = valid_response
      credential.destroy!
      expect(action(response.to_json)).to be_falsey
    end

    it "raises database errors" do
      response = valid_response
      allow(Admin::Credential).to receive(:find_by!).and_raise(ActiveRecord::ConnectionNotEstablished)
      expect { action(response.to_json) }.to raise_error(ActiveRecord::ConnectionNotEstablished)
    end

    it_behaves_like "rejects malformed responses"
  end

  describe "#webauthn_register!" do
    before do
      Koi::Current.session = admin.sessions.create!(user_agent: "Rails Testing", ip_address: "127.0.0.1")
    end

    def valid_response
      controller.view_context.webauthn_registration_options_value # sets the challenge in the session
      client.create(challenge: controller.session[:registration_challenge])
    end

    def action(response)
      controller.webauthn_register!(response)
    end

    it "creates a credential for a valid response" do
      expect { action(valid_response.to_json) }.to change(admin.credentials, :count).by(1)
    end

    it_behaves_like "rejects malformed responses"
  end
end
