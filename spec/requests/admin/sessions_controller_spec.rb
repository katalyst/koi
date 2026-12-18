# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::SessionsController do
  describe "GET /admin/sessions/new" do
    def action = get(new_admin_session_path)

    it "renders successfully" do
      action
      expect(response).to have_http_status(:success)
    end

    it "shows flash alerts as errors" do
      get admin_session_invitation_path("invalid")
      follow_redirect!
      expect(response.body).to include("Token invalid or consumed already")
    end
  end

  describe "POST /admin/sessions" do
    def action(*credentials, response: webauthn_response(*credentials).to_json, redirect: nil)
      post admin_session_path, params: { admin: { response: }, redirect: }.compact, as: :turbo_stream
    end

    it "redirects to the dashboard" do
      action(create_admin_credential)
      expect(response).to have_http_status(:see_other).and(redirect_to(admin_dashboard_path))
    end

    it "redirects to a local redirect param" do
      action(create_admin_credential, redirect: "/admin/profile")
      expect(response).to have_http_status(:see_other).and(redirect_to("/admin/profile"))
    end

    it "ignores an external redirect param" do
      action(create_admin_credential, redirect: "https://attacker.example/admin")
      expect(response).to have_http_status(:see_other).and(redirect_to(admin_dashboard_path))
    end

    it "creates the admin session" do
      credential = create_admin_credential
      expect { action(credential) }.to(change { credential.admin.sessions.count }.by(1))
    end

    it "updates login metadata" do
      credential = create_admin_credential
      expect { action(credential) }.to(change { credential.admin.reload.last_sign_in_at })
    end

    it "updates credential count" do
      credential = create_admin_credential
      expect { action(credential) }.to(change { credential.reload.sign_count })
    end

    it "touches the credential" do
      credential = create_admin_credential
      expect { action(credential) }.to(change { credential.reload.updated_at })
    end

    it "rejects an invalid response" do
      action(response: { id: 123 }.to_json)
      expect(response).to have_http_status(:unprocessable_content).and(have_rendered("new"))
    end

    it "shows an error when sign in fails" do
      action(response: { id: 123 }.to_json)
      expect(response.body).to include("Passkey sign in failed")
    end

    it "rejects rate limited requests" do
      allow(described_class.cache_store).to receive(:increment).and_return(11)
      action(response: { id: 123 }.to_json)
      expect(response).to have_http_status(:too_many_requests).and(have_rendered("new"))
    end

    it "shows an error when rate limited" do
      allow(described_class.cache_store).to receive(:increment).and_return(11)
      action(response: { id: 123 }.to_json)
      expect(response.body).to include("Try again later.")
    end

    it "rejects archived users" do
      credential = create_admin_credential
      credential.admin.archive!
      action(credential)
      expect(response).to have_http_status(:unprocessable_content).and(have_rendered("new"))
    end

    it "rejects unknown credentials" do
      current_authenticator.create(challenge: Base64.urlsafe_encode64(SecureRandom.random_bytes(32)))
      action
      expect(response).to have_http_status(:unprocessable_content).and(have_rendered("new"))
    end

    it "rejects a replayed response" do
      credential = create_admin_credential
      replay     = webauthn_response(credential).to_json
      action(response: replay)
      action(response: replay)
      expect(response).to have_http_status(:unprocessable_content).and(have_rendered("new"))
    end

    it "rejects a response signed for a previous challenge" do
      credential = create_admin_credential
      stale      = webauthn_response(credential).to_json
      get new_admin_session_path # issues a fresh challenge
      action(response: stale)
      expect(response).to have_http_status(:unprocessable_content).and(have_rendered("new"))
    end
  end

  describe "DELETE /admin/session" do
    let(:admin) { create(:admin_user) }

    def action
      delete admin_session_path, as: :turbo_stream
    end

    before { sign_in_admin(admin) }

    it "renders successfully" do
      action
      expect(response).to redirect_to(new_admin_session_path)
    end

    it "destroys all admin sessions" do
      admin.sessions.create!(user_agent: "Other browser", ip_address: "127.0.0.2")

      expect { action }.to change { admin.sessions.count }.to(0)
    end

    it "destroys all device authorizations" do
      create(:admin_device_authorization, :approved, admin_user: admin)

      expect { action }.to change { admin.device_authorizations.count }.to(0)
    end

    it "updates logout metadata" do
      expect { action }.to change { admin.reload.last_sign_out_at }.from(nil).to be_present
    end

    it "returns an authentication error when there is no session to delete" do
      sign_out_admin
      action
      expect(response).to have_http_status(:forbidden)
    end
  end
end
