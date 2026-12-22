# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::AdminUsers::CredentialsController do
  subject { action && response }

  let(:admin) { create(:admin_user) }

  before { sign_in_admin(admin) }

  describe "GET /admin/credentials/:id" do
    let(:action) do
      get admin_credential_path(credential), params: { admin_credential: credential_params }
    end
    let!(:credential) do
      admin.credentials.create!(nickname: "test", external_id: "asdf", public_key: "asdf")
    end

    let(:credential_params) { { nickname: "updated" } }

    it_behaves_like "requires admin"

    it { is_expected.to have_http_status(:ok).and(render_template(:show)) }

    it_behaves_like "with admin bearer token" do
      it "fails with an authentication error" do
        get(admin_credential_path(credential), headers:, params: { admin_credential: credential_params })

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "PATCH /admin/credentials/:id" do
    let(:action) do
      patch admin_credential_path(credential), params: { admin_credential: credential_params }
    end
    let!(:credential) do
      admin.credentials.create!(nickname: "test", external_id: "asdf", public_key: "asdf")
    end

    let(:credential_params) { { nickname: "updated" } }

    it_behaves_like "requires admin"

    it { is_expected.to have_http_status(:see_other).and(redirect_to(admin_profile_path)) }

    it "updates the credential" do
      expect { action }.to change { credential.reload.nickname }.to("updated")
    end

    it_behaves_like "with admin bearer token" do
      it "fails with an authentication error" do
        patch(admin_credential_path(credential), headers:, params: { admin_credential: credential_params })

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "DELETE /admin/credentials/:id" do
    let(:action) do
      delete admin_credential_path(credential), as: :turbo_stream
    end

    let!(:credential) do
      admin.credentials.create!(nickname:    "test",
                                external_id: "asdf",
                                public_key:  "asdf",
                                sign_count:  0)
    end

    it_behaves_like "requires admin"

    it "returns to the user page" do
      action
      expect(response).to have_http_status(:see_other).and(redirect_to(admin_profile_path))
    end

    it "destroys an admin credential" do
      expect { action }.to(change { admin.credentials.reload.count }.by(-1))
    end

    it_behaves_like "with admin bearer token" do
      it "fails with an authentication error" do
        delete(admin_credential_path(credential), headers:, as: :turbo_stream)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
