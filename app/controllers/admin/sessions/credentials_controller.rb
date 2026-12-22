# frozen_string_literal: true

module Admin
  module Sessions
    class CredentialsController < ApplicationController
      include Koi::Controller::InvitationScoped
      include Koi::Controller::HasWebauthn

      before_action :check_authorization!

      def create
        unless invitation&.usable?
          return redirect_to(admin_session_invitation_path(invitation_token), status: :see_other)
        end

        credential = admin_user.credentials.new(nickname: webauthn_nickname)

        if invitation.register(credential,
                               challenge: session.delete(:registration_challenge),
                               response:  credential_params[:response])
          redirect_to(new_admin_session_path, status: :see_other, notice: t("koi.auth.account_ready"))
        else
          respond_to do |format|
            format.html do
              render("admin/sessions/invitations/show",
                     status: :unprocessable_content,
                     locals: { invitation:, credential: })
            end
          end
        end
      end

      private

      def check_authorization!
        if Koi::Current.device_authorization
          head(:forbidden)
        elsif admin_signed_in?
          redirect_to(admin_session_invitation_path(invitation_token), status: :see_other)
        end
      end

      def credential_params
        params.expect(admin_credential: %i[response])
      end
    end
  end
end
