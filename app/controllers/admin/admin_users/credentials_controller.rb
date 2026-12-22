# frozen_string_literal: true

module Admin
  module AdminUsers
    class CredentialsController < ApplicationController
      before_action :requires_session_authentication!
      before_action :set_credential, only: %i[show update destroy]

      before_action :check_authorization!

      attr_reader :credential

      delegate :admin_user, to: :credential

      def show
        render locals: { credential: }
      end

      def update
        if credential.update(credential_params)
          redirect_to(admin_profile_path, status: :see_other)
        else
          render :show, locals: { credential: }, status: :unprocessable_content
        end
      end

      def destroy
        credential.destroy!

        redirect_to(admin_profile_path, status: :see_other)
      end

      private

      def credential_params
        params.expect(admin_credential: %i[nickname])
      end

      def set_credential
        @credential = Credential.find(params.expect(:id))
      end

      def check_authorization!
        head(:forbidden) unless admin_user == current_admin_user
      end
    end
  end
end
