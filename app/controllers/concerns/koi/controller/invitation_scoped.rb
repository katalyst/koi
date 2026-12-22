# frozen_string_literal: true

module Koi
  module Controller
    module InvitationScoped
      extend ActiveSupport::Concern

      included do
        before_action :set_invitation

        attr_reader :invitation

        delegate :admin_user, to: :invitation, allow_nil: true
      end

      private

      def invitation_token
        if controller_name == "invitations"
          params[:token]
        else
          params[:invitation_token]
        end
      end

      def set_invitation
        @invitation = Admin::Invitation.find_by_token_for(:sign_in, invitation_token)
      end
    end
  end
end
