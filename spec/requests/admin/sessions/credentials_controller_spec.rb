# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Sessions::CredentialsController do
  include ActiveSupport::Testing::TimeHelpers

  let(:client) { WebAuthn::FakeClient.new("http://www.example.com") }
  let(:invited) { create(:admin, name: "Jane Doe") }
  let(:invitation) { create(:admin_invitation, admin_user: invited) }
  let(:token) { invitation.generate_token_for(:sign_in) }

  describe "POST /admin/session/invitations/:token/credentials" do
    # Opens the link, as the invited admin's browser does, and answers its passkey challenge.
    def passkey_for_link
      get admin_session_invitation_path(token)
      client.create(challenge: session[:registration_challenge]).to_json
    end

    def action(response = passkey_for_link, headers: {})
      post admin_session_invitation_credentials_path(token), headers:, params: { admin_credential: { response: } }
    end

    def expect_nothing_saved
      expect(invited.credentials.count).to eq(0)
      expect(invitation.reload).not_to be_consumed
    end

    def expect_returned_to_invitation
      expect(response).to have_http_status(:see_other).and(redirect_to(admin_session_invitation_path(token)))
      expect(flash).to be_empty
    end

    def expect_invitation_shown_again
      expect(response).to have_http_status(:unprocessable_content).and(have_rendered("admin/sessions/invitations/show"))
    end

    it "saves a passkey for the invited admin" do
      expect { action }.to change { invited.credentials.count }.by(1)
    end

    it "uses up the invitation" do
      action

      expect(invitation.reload).to be_consumed
    end

    it "signs nobody in", :aggregate_failures do
      action

      expect(cookies[:admin_session_id]).to be_blank
      expect(Admin::Session.count).to eq(0)
    end

    it "asks the admin to sign in with their new passkey", :aggregate_failures do
      action

      expect(response).to have_http_status(:see_other).and(redirect_to(new_admin_session_path))
      follow_redirect!
      expect(response.body).to include("Your account is ready.")
    end

    it "keeps the admin's existing passkeys" do
      existing = create_admin_credential(admin: invited)

      action

      expect(invited.credentials.reload).to include(existing).and(have_attributes(size: 2))
    end

    it "filters the token from logged parameters" do
      action

      expect(request.filtered_parameters.to_s).not_to include(token)
    end

    it "shows the invitation again for a request without a response", :aggregate_failures do
      passkey_for_link
      action("")

      expect_invitation_shown_again
      expect_nothing_saved
    end

    it "shows the invitation again for a response signed for a previous challenge", :aggregate_failures do
      stale = passkey_for_link
      passkey_for_link # issues a fresh challenge

      action(stale)

      expect_invitation_shown_again
      expect_nothing_saved
    end

    it "refuses a passkey that arrives after the invitation expires", :aggregate_failures do
      passkey = passkey_for_link

      travel_to(invitation.expires_at + 1.second) { action(passkey) }

      expect_returned_to_invitation
      expect_nothing_saved
    end

    it "refuses a passkey that arrives after the invitation is used", :aggregate_failures do
      passkey = passkey_for_link
      invitation.consume

      action(passkey)

      expect_returned_to_invitation
      expect(invited.credentials.count).to eq(0)
    end

    it "refuses an admin signed in as someone else", :aggregate_failures do
      other   = create(:admin)
      passkey = passkey_for_link
      sign_in_admin(other)

      action(passkey)

      expect_returned_to_invitation
      expect_nothing_saved
      expect(other.credentials.count).to eq(0)
    end

    it "refuses the invited admin when they are already signed in", :aggregate_failures do
      passkey = passkey_for_link
      sign_in_admin(invited)

      action(passkey)

      expect_returned_to_invitation
      expect_nothing_saved
    end

    it_behaves_like "with admin bearer token" do
      it "is forbidden", :aggregate_failures do
        action(headers:)

        expect(response).to have_http_status(:forbidden)
        expect_nothing_saved
      end
    end

    it_behaves_like "with role bearer token" do
      it "is forbidden", :aggregate_failures do
        action(headers:)

        expect(response).to have_http_status(:forbidden)
        expect_nothing_saved
      end
    end
  end
end
