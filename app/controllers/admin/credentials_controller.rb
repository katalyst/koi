# frozen_string_literal: true

module Admin
  class CredentialsController < ApplicationController
    include Koi::Controller::HasWebauthn

    before_action :requires_session_authentication!
    before_action :set_admin_user, only: %i[new create]
    before_action :set_credential, only: %i[show update destroy]

    before_action :check_authorization!

    attr_reader :admin_user, :credential

    def show
      render locals: { credential: }
    end

    def new
      render locals: { admin_user: }
    end

    def create
      if webauthn_register!(credential_params[:response])
        return redirect_to(admin_root_path, status: :see_other) if %r{/credentials/new$}.match?(request.referer)

        redirect_back_or_to(admin_profile_path, status: :see_other)
      else
        respond_to do |format|
          format.html { render(:new, status: :unprocessable_content, locals: { admin_user: }) }
        end
      end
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
      params.expect(admin_credential: %i[nickname response])
    end

    def set_admin_user
      @admin_user = current_admin_user
    end

    def set_credential
      @credential = Credential.find(params.expect(:id))
      @admin_user = @credential.admin
    end

    def check_authorization!
      head(:forbidden) unless admin_user == current_admin_user
    end
  end
end
