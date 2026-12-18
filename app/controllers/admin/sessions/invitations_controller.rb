# frozen_string_literal: true

module Admin
  module Sessions
    class InvitationsController < ApplicationController
      include Koi::Controller::RecordsAuthentication

      before_action :set_invitation

      attr_reader :admin_user, :invitation

      def show
        render locals: { admin_user:, token: params[:token] }
      end

      def update
        return refuse unless invitation.consume

        create_admin_session!(admin_user)

        if admin_user.credentials.any?
          redirect_to(admin_root_path, status: :see_other)
        else
          redirect_to(new_admin_profile_credential_path, status: :see_other)
        end
      end

      private

      def set_invitation
        @invitation = Admin::Invitation.find_by_token_for(:sign_in, params[:token])
        @admin_user = invitation&.admin_user

        refuse unless invitation&.usable?
      end

      def refuse
        redirect_to(new_admin_session_path, status: :see_other, alert: I18n.t("koi.auth.token_invalid"))
      end
    end
  end
end
