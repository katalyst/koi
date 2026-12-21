# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::ProfilesController do
  let(:admin) { create(:admin_user) }

  before { sign_in_admin(admin) }

  describe "GET /admin/profile" do
    let(:action) { get admin_profile_path }

    it_behaves_like "requires admin"

    it "renders successfully" do
      action
      expect(response).to have_http_status(:success)
    end

    it "lists the signed-in admin's invitation links" do
      create(:admin_invitation, admin_user: admin, created_by: create(:admin, name: "Alice Sender"))

      action

      list = ActionView::RecordIdentifier.dom_id(admin, :invitations)
      expect(response.parsed_body).to have_css("##{list} tbody tr", text: "Alice Sender")
    end

    it "heads the list of links as invitation links" do
      action

      expect(response.parsed_body).to have_css("h3", text: "Invitation links")
    end

    it_behaves_like "with admin bearer token" do
      it "fails with an authentication error" do
        get(admin_profile_path, headers:)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "GET /admin/profile/edit" do
    let(:action) { get edit_admin_profile_path }

    it_behaves_like "requires admin"

    it "renders successfully" do
      action
      expect(response).to have_http_status(:success)
    end

    it_behaves_like "with admin bearer token" do
      it "fails with an authentication error" do
        get(edit_admin_profile_path, headers:)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "PATCH /admin/profile" do
    let(:action) { patch admin_profile_path, params: { admin_user: admin_params } }
    let(:admin_params) { attributes_for(:admin_user) }

    it_behaves_like "requires admin"

    it "renders successfully" do
      action
      expect(response).to redirect_to(admin_profile_path)
    end

    it_behaves_like "with admin bearer token" do
      it "fails with an authentication error" do
        patch(admin_profile_path, headers:, params: { admin_user: admin_params })

        expect(response).to have_http_status(:forbidden)
      end
    end

    it "updates name" do
      expect { action }.to(change { admin.reload.name })
    end

    context "with errors" do
      let(:admin_params) { { name: "" } }

      it "renders with errors" do
        action
        expect(response.body).to have_css("#admin-user-name-error")
      end
    end
  end
end
