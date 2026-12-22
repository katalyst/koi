# frozen_string_literal: true

require "rails_helper"
require "webauthn/fake_client"

RSpec.describe Admin::Credential do
  subject(:credential) { create(:admin).credentials.build(nickname: "test") }

  it { is_expected.to validate_presence_of(:external_id) }
  it { is_expected.to validate_presence_of(:public_key) }
  it { is_expected.to validate_presence_of(:nickname) }
  it { is_expected.to validate_presence_of(:sign_count) }

  it { is_expected.to belong_to(:admin).class_name("Admin::User") }

  # Responses from the browser are passed straight to the webauthn gem, which raises all sorts of errors on bad
  # input. The contract: a well-formed response authenticates or registers; anything else returns a falsey value
  # rather than raising. Verification itself is the gem's job and isn't tested here.
  describe "passkeys" do
    let(:admin) { create(:admin) }
    let(:origin) { "http://www.example.com" }
    let(:client) { WebAuthn::FakeClient.new(origin) }
    let(:relying_party) { WebAuthn::RelyingParty.new(name: "Koi", allowed_origins: [origin]) }

    def register(credential = admin.credentials.new(nickname: "My key"), response: nil)
      challenge = credential.registration_options(relying_party:).challenge
      response  = yield client.create(challenge:) if block_given?

      credential.register(relying_party:, challenge:, response:)
    end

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
          expect(action { value }).to be_falsey
        end
      end

      it "rejects a response with fields of the wrong type" do
        expect(action { |valid| valid.deep_merge("response" => { "clientDataJSON" => {} }).to_json }).to be_falsey
      end
    end

    describe "#registration_options" do
      it "names the admin and leaves out passkeys they already have", :aggregate_failures do
        register(&:to_json)

        options = admin.credentials.new.registration_options(relying_party:)

        expect(options.user).to have_attributes(id: admin.reload.webauthn_id, name: admin.email)
        expect(options.exclude).to eq(admin.credentials.pluck(:external_id))
      end

      it "keeps the admin's webauthn id" do
        credential = admin.credentials.new
        credential.registration_options(relying_party:)

        expect { credential.registration_options(relying_party:) }.not_to(change { admin.reload.webauthn_id })
      end
    end

    describe "#register" do
      def action(&) = register(&)

      it "saves the passkey for a valid response", :aggregate_failures do
        expect(action(&:to_json)).to be(true)
        expect(described_class.where(admin:).count).to eq(1)
      end

      it_behaves_like "rejects malformed responses"
    end

    describe ".authenticate" do
      let!(:passkey) { admin.credentials.new(nickname: "My key").tap { |credential| register(credential, &:to_json) } }

      def action
        challenge = relying_party.options_for_authentication.challenge
        response  = yield client.get(challenge:, allow_credentials: [passkey.external_id])

        described_class.authenticate(relying_party:, challenge:, response:)
      end

      it "returns the passkey for a valid response" do
        expect(action(&:to_json)).to eq(passkey)
      end

      it "records the use of the passkey" do
        expect { action(&:to_json) }.to(change { passkey.reload.sign_count })
      end

      it "rejects an unknown passkey" do
        expect(action { |valid| passkey.destroy! && valid.to_json }).to be_falsey
      end

      it "raises database errors" do
        allow(described_class).to receive(:find_by!).and_raise(ActiveRecord::ConnectionNotEstablished)

        expect { action(&:to_json) }.to raise_error(ActiveRecord::ConnectionNotEstablished)
      end

      it_behaves_like "rejects malformed responses"
    end
  end
end
