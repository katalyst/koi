# frozen_string_literal: true

module Admin
  module Sessions
    class InvitationsController < ApplicationController
      include Koi::Controller::InvitationScoped
      include Koi::Controller::HasWebauthn
      include Koi::Controller::RecordsAuthentication

      before_action :check_authorization!, only: :update

      def show
        if invitation&.usable?
          return render(:authenticated, locals: { invitation: }) if admin_signed_in?

          render locals: { invitation:, credential: admin_user.credentials.new }
        else
          render(:invalid, status: :not_found)
        end
      end

      def update
        if invitation&.consume
          create_admin_session!(admin_user)

          redirect_to(admin_root_path, status: :see_other)
        else
          redirect_to(admin_session_invitation_path(invitation_token), status: :see_other)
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
    end
  end
end
