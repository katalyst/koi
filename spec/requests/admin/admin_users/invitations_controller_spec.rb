# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::AdminUsers::InvitationsController do
  subject { action && response }

  describe "POST /admin/admin_users/:admin_user_id/invitations" do
    let(:action) { post admin_admin_user_invitations_path(admin), as: :turbo_stream }
    let(:admin) { create(:admin) }

    before { sign_in_admin(admin) }

    it_behaves_like "requires admin"

    it { is_expected.to be_successful }

    it "renders the token" do
      action
      expect(response.body).to have_css("turbo-stream[action=replace][target='invite']")
    end

    it "records an invitation for the admin user, sent by the signed-in admin" do
      recipient = create(:admin)

      expect { post admin_admin_user_invitations_path(recipient), as: :turbo_stream }
        .to change { Admin::Invitation.where(admin_user: recipient, created_by: admin).count }.by(1)
    end

    it "renders a link to the recorded invitation" do
      recipient = create(:admin)

      post admin_admin_user_invitations_path(recipient), as: :turbo_stream

      token = response.body[%r{/admin/session/invitations/([^"]+)}, 1]
      expect(Admin::Invitation.find_by_token_for(:sign_in, token)).to eq(Admin::Invitation.last)
    end

    it_behaves_like "with admin bearer token" do
      it "fails with an authentication error" do
        post(admin_admin_user_invitations_path(admin), headers:, as: :turbo_stream)

        expect(response).to have_http_status(:forbidden)
      end
    end

    it_behaves_like "with role bearer token" do
      it "fails with an authentication error" do
        post(admin_admin_user_invitations_path(admin), headers:, as: :turbo_stream)

        expect(response).to have_http_status(:forbidden)
      end

      it "does not render a sign-in link" do
        post(admin_admin_user_invitations_path(admin), headers:, as: :turbo_stream)

        expect(response.body).not_to include("/admin/session/invitations/")
      end
    end
  end
end
