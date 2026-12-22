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

  def expect_refused
    expect(response).to have_http_status(:not_found)
    expect(response.body).to include("This invitation link doesn’t work")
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

    it "says who sent the invitation" do
      action(token(invitation(created_by: create(:admin, name: "Jo Brown"))))

      expect(response.body).to include("Jo Brown invited you to sign in to")
    end

    it "names nobody when the invitation has no sender" do
      action(token(invitation(created_by: nil)))

      expect(response.body).not_to include("invited you")
    end

    it "names nobody when the admin invited themselves" do
      admin = create(:admin)

      action(token(invitation(admin_user: admin, created_by: admin)))

      expect(response.body).not_to include("invited you")
    end

    it "says when the invitation expires" do
      travel_to(Time.zone.local(2026, 12, 22, 15, 27)) { action }

      expect(response.body).to include("This invitation expires at 5:27pm.")
    end

    it "explains passkeys" do
      action

      expect(response.parsed_body.at_css("a[href='https://fidoalliance.org/passkeys/']").text)
        .to include("What is a passkey?")
    end

    it "offers to create a passkey or sign in without one", :aggregate_failures do
      action

      expect(response.parsed_body.css("button").map { |button| button.text.squish })
        .to eq(["Create a passkey", "Sign in without creating a passkey"])
      expect(response.body).to include("To sign in again later, you’ll need a new invitation.")
    end

    it "filters the token from logged parameters" do
      action

      expect(request.filtered_parameters).to include("token" => "[FILTERED]")
    end

    it "issues a passkey challenge for the invited admin", :aggregate_failures do
      admin = create(:admin, email: "jane@example.com")

      action(token(invitation(admin_user: admin)))

      options = response.parsed_body.at_css("[data-webauthn-registration-options-value]")
      expect(session[:registration_challenge]).to be_present
      expect(options).to be_present
      expect(JSON.parse(options["data-webauthn-registration-options-value"])).to include(
        "challenge" => session[:registration_challenge],
        "user"      => include("name" => "jane@example.com"),
      )
    end

    it "tells an admin signed in as someone else to sign out first", :aggregate_failures do
      made = invitation(admin_user: create(:admin, name: "Jane Doe"))
      sign_in_admin(create(:admin, name: "Jo Brown"))

      action(token(made))

      expect(response).to have_http_status(:ok).and(have_rendered(:authenticated))
      expect(response.body).to include("signed in as Jo Brown")
      expect(response.parsed_body.css("main button")).to be_empty
      expect(response.parsed_body.at_css("main a")).to have_attributes(
        text: "Jane Doe",
        to_h: include("href" => admin_admin_user_path(made.admin_user)),
      )
    end

    it "tells the invited admin when they are already signed in", :aggregate_failures do
      made = invitation
      sign_in_admin(made.admin_user)

      action(token(made))

      expect(response).to have_http_status(:ok).and(have_rendered(:authenticated))
      expect(response.parsed_body.at_css("main a")["href"]).to eq(admin_profile_path)
    end

    it "refuses an expired invitation when signed in" do
      sign_in_admin

      action(token(invitation(:expired)))

      expect_refused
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
    def action(token = self.token, headers: {})
      patch(admin_session_invitation_path(token), headers:)
    end

    def expect_returned_to(token)
      expect(response).to have_http_status(:see_other).and(redirect_to(admin_session_invitation_path(token)))
      expect(flash).to be_empty
    end

    it "signs in the invited admin" do
      admin = create(:admin)

      expect { action(token(invitation(admin_user: admin))) }.to change { admin.sessions.count }.by(1)
    end

    it "shows the dashboard" do
      action

      expect(response).to have_http_status(:see_other).and(redirect_to(admin_root_path))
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

      expect_returned_to(token(made))
    end

    it "refuses an expired invitation" do
      made = invitation(:expired)

      expect { action(token(made)) }.not_to(change { made.admin_user.sessions.count })

      expect_returned_to(token(made))
    end

    it "refuses a used invitation" do
      made = invitation(:consumed)

      expect { action(token(made)) }.not_to(change { made.admin_user.sessions.count })

      expect_returned_to(token(made))
    end

    it "refuses an invitation for an archived admin" do
      made = invitation
      made.admin_user.archive!

      expect { action(token(made)) }.not_to change(Admin::Session, :count)

      expect_returned_to(token(made))
    end

    it "refuses a tampered token" do
      tampered = "#{token}x"

      action(tampered)

      expect_returned_to(tampered)
    end

    it "refuses an invalid token" do
      action("token")

      expect_returned_to("token")
    end

    it "refuses an admin signed in as someone else", :aggregate_failures do
      made = invitation
      sign_in_admin

      expect { action(token(made)) }.not_to change(Admin::Session, :count)

      expect_returned_to(token(made))
      expect(made.reload).not_to be_consumed
    end

    it "refuses the invited admin when they are already signed in", :aggregate_failures do
      made = invitation
      sign_in_admin(made.admin_user)

      expect { action(token(made)) }.not_to change(Admin::Session, :count)

      expect_returned_to(token(made))
      expect(made.reload).not_to be_consumed
    end

    it_behaves_like "with admin bearer token" do
      it "is forbidden", :aggregate_failures do
        made = invitation

        action(token(made), headers:)

        expect(response).to have_http_status(:forbidden)
        expect(made.reload).not_to be_consumed
      end
    end

    it_behaves_like "with role bearer token" do
      it "is forbidden", :aggregate_failures do
        made = invitation

        action(token(made), headers:)

        expect(response).to have_http_status(:forbidden)
        expect(made.reload).not_to be_consumed
      end
    end
  end
end
