# frozen_string_literal: true

module Admin
  module AdminUsers
    # Generates an invitation link that signs in as the given admin user.
    class InvitationsController < ApplicationController
      before_action :requires_session_authentication!
      before_action :set_admin_user

      attr_reader :admin_user

      def create
        invitation = admin_user.invitations.create!(created_by: Koi::Current.admin_user)

        render locals: { admin_user:, token: invitation.generate_token_for(:sign_in) }
      end

      private

      def set_admin_user
        @admin_user = Admin::User.with_archived.find(params.expect(:admin_user_id))

        head(:not_found) unless admin_user.can_sign_in?
      end
    end
  end
end
