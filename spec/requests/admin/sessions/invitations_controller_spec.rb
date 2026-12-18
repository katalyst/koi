# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Sessions::InvitationsController do
  include ActiveSupport::Testing::TimeHelpers

  def invitation(*traits, admin_user: create(:admin), **attributes)
    create(:admin_invitation, *traits, admin_user:, **attributes)
  end

  def token(invitation = self.invitation)
    invitation.generate_token_for(:sign_in)
  end

  def sign_in(admin)
    admin.sessions.create!(ip_address: "127.0.0.1", user_agent: "RSpec")
  end

  def expect_refused
    expect(response).to redirect_to(new_admin_session_path)
    expect(flash[:alert]).to include("Token invalid or consumed already")
  end

  describe "GET /admin/session/invitations/:token" do
    def action(token = self.token)
      get admin_session_invitation_path(token)
    end

    it "welcomes the invited admin" do
      admin = create(:admin, name: "Jane Doe")

      action(token(invitation(admin_user: admin)))

      expect(response.body).to include("Welcome, Jane Doe")
    end

    it "filters the token from logged parameters" do
      action

      expect(request.filtered_parameters).to include("token" => "[FILTERED]")
    end

    it "does not use up the invitation" do
      made = invitation

      action(token(made))

      expect(made.reload).not_to be_consumed
    end

    it "refuses an expired invitation" do
      action(token(invitation(:expired)))

      expect_refused
    end

    it "refuses a used invitation" do
      action(token(invitation(:consumed)))

      expect_refused
    end

    it "refuses an invitation the admin has signed in since" do
      made = invitation
      travel_to(1.second.from_now) { sign_in(made.admin_user) }

      action(token(made))

      expect_refused
    end

    it "refuses an invitation for an archived admin" do
      made = invitation
      made.admin_user.archive!

      action(token(made))

      expect_refused
    end

    it "refuses a tampered token" do
      action("#{token}x")

      expect_refused
    end

    it "refuses an invalid token" do
      action("token")

      expect_refused
    end
  end

  describe "PATCH /admin/session/invitations/:token" do
    def action(token = self.token)
      patch admin_session_invitation_path(token)
    end

    it "signs in the invited admin" do
      admin = create(:admin)

      expect { action(token(invitation(admin_user: admin))) }.to change { admin.sessions.count }.by(1)
    end

    it "asks an admin without a passkey to create one" do
      action

      expect(response).to redirect_to(new_admin_profile_credential_path)
    end

    it "signs in an admin with a passkey and shows the dashboard" do
      admin = create(:admin)
      create_admin_credential(admin:)

      action(token(invitation(admin_user: admin)))

      expect(response).to redirect_to(admin_root_path)
    end

    it "records the sign-in on the admin" do
      admin = create(:admin)

      expect { action(token(invitation(admin_user: admin))) }
        .to change { admin.reload.last_sign_in_at }.from(nil).to be_present
    end

    it "filters the token from logged parameters" do
      action

      expect(request.filtered_parameters).to include("token" => "[FILTERED]")
    end

    it "uses up the invitation" do
      made = invitation

      action(token(made))

      expect(made.reload).to be_consumed
    end

    it "refuses the same link a second time" do
      made = invitation
      action(token(made))
      reset!

      expect { action(token(made)) }.not_to(change { made.admin_user.sessions.count })

      expect_refused
    end

    it "refuses an expired invitation" do
      made = invitation(:expired)

      expect { action(token(made)) }.not_to(change { made.admin_user.sessions.count })

      expect_refused
    end

    it "refuses a used invitation" do
      made = invitation(:consumed)

      expect { action(token(made)) }.not_to(change { made.admin_user.sessions.count })

      expect_refused
    end

    it "refuses an invitation the admin has signed in since" do
      made = invitation
      travel_to(1.second.from_now) { sign_in(made.admin_user) }

      expect { action(token(made)) }.not_to(change { made.admin_user.sessions.count })

      expect_refused
    end

    it "refuses an invitation for an archived admin" do
      made = invitation
      made.admin_user.archive!

      expect { action(token(made)) }.not_to change(Admin::Session, :count)

      expect_refused
    end

    it "refuses a tampered token" do
      action("#{token}x")

      expect_refused
    end

    it "refuses an invalid token" do
      action("token")

      expect_refused
    end
  end
end
