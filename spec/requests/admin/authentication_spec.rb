# frozen_string_literal: true

require "rails_helper"

RSpec.describe "admin authentication" do
  include ActiveSupport::Testing::TimeHelpers

  describe "GET /admin/dashboard" do
    def action = get "/admin/dashboard"

    it "renders dashboard when signed in" do
      sign_in_admin
      action
      expect(response).to have_http_status(:ok).and(render_template("admin/dashboards/show"))
    end

    it "redirects anonymous users to sign in" do
      action
      expect(response).to have_http_status(:see_other).and(redirect_to("/admin/session/new"))
    end

    it "redirects expired sessions to sign in" do
      admin = create(:admin_user)
      sign_in_admin(admin)
      admin.sessions.destroy_all

      action

      aggregate_failures do
        expect(response).to have_http_status(:see_other).and(redirect_to("/admin/session/new"))
        expect(cookies[:admin_session_id]).to be_blank
      end
    end

    it "redirects sessions unused for more than 30 days to sign in", :aggregate_failures do
      sign_in_admin
      travel 31.days

      action

      expect(response).to have_http_status(:see_other).and(redirect_to("/admin/session/new"))
      expect(cookies[:admin_session_id]).to be_blank
    end

    it "records that a session was used" do
      admin = sign_in_admin
      travel 2.hours

      expect { action }.to(change { admin.sessions.sole.updated_at }.to(be_within(1.minute).of(Time.current)))
    end

    it "records use at most once an hour" do
      admin = sign_in_admin
      travel 30.minutes

      expect { action }.not_to(change { admin.sessions.sole.updated_at })
    end

    context "with a bearer token" do
      let(:device_authorization) { create(:admin_device_authorization, :approved) }

      def action(token: device_authorization.generate_token_for(:api_access))
        get "/admin/dashboard", headers: { "Authorization" => "Bearer #{token}" }
      end

      it "renders successfully without creating a session" do
        action
        aggregate_failures do
          expect(response).to have_http_status(:ok).and(render_template("admin/dashboards/show"))
          expect(Admin::Session.count).to eq(0)
        end
      end

      it "rejects invalid tokens" do
        action(token: "invalid")

        expect(response).to have_http_status(:unauthorized)
      end

      it "rejects deleted tokens" do
        token = device_authorization.generate_token_for(:api_access)
        device_authorization.destroy
        action(token:)

        expect(response).to have_http_status(:unauthorized)
      end

      it "rejects tokens issued before the last admin sign in" do
        token = device_authorization.generate_token_for(:api_access)
        device_authorization.admin_user.update!(last_sign_in_at: 1.second.from_now)

        action(token:)

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "GET //admin/dashboard" do
    # Rails routes repeated slashes as if they were single slashes
    def action = get "http://www.example.com//admin/dashboard"

    it "renders dashboard when signed in" do
      sign_in_admin
      action
      expect(response).to have_http_status(:ok).and(render_template("admin/dashboards/show"))
    end

    it "redirects anonymous users to sign in" do
      action
      expect(response).to have_http_status(:see_other).and(redirect_to("/admin/session/new"))
    end
  end

  describe "GET /admin/session/new" do
    def action = get "/admin/session/new"

    it "renders sign in for anonymous users" do
      action
      expect(response).to have_http_status(:ok).and(render_template("admin/sessions/new"))
    end
  end

  # Only the session resource is exempt from authentication, not every path that shares its prefix
  %w[/admin/sessions /admin/sessions/1 /admin/session_types /admin/session-types /admin/session.json].each do |path|
    it "redirects anonymous users from GET #{path} to sign in" do
      get path
      expect(response).to have_http_status(:see_other).and(redirect_to("/admin/session/new"))
    end
  end

  # Only "/admin" and paths under it are admin paths, not every path that shares its prefix
  describe "GET /administrator" do
    def action = get "/administrator"

    it "is not an admin path" do
      action
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /admin" do
    def action = get "/admin"

    it "redirects anonymous users to sign in" do
      action
      expect(response).to have_http_status(:see_other).and(redirect_to("/admin/session/new"))
    end
  end

  describe "GET /admin/guess" do
    def action = get "/admin/guess"

    it "redirects anonymous users to sign in" do
      action
      expect(response).to have_http_status(:see_other).and(redirect_to("/admin/session/new"))
    end
  end
end
