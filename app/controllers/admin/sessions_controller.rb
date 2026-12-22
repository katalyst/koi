# frozen_string_literal: true

module Admin
  class SessionsController < ApplicationController
    include Koi::Controller::HasWebauthn
    include Koi::Controller::RecordsAuthentication

    before_action :redirect_authenticated, only: %i[new], if: :admin_signed_in?
    before_action :requires_session_authentication!, only: %i[destroy]
    before_action :authenticate_local_admin, only: %i[new], if: -> { Koi.config.authenticate_local_admins }

    rate_limit to: 10, within: 3.minutes, only: :create, with: -> do
      @admin_user = Admin::User.new

      admin_user.errors.add(:base, t("koi.auth.too_many_requests"))

      respond_to do |format|
        format.html { render(:new, status: :too_many_requests, locals: { admin_user: }) }
      end
    end

    attr_reader :admin_user

    def new
      @admin_user = Admin::User.new

      respond_to do |format|
        format.html { render locals: { admin_user: } }
      end
    end

    def create
      credential = Admin::Credential.authenticate(challenge: session.delete(:authentication_challenge),
                                                  response:  session_params[:response])

      # An archived admin's passkey has no admin
      if (@admin_user = credential&.admin)
        create_admin_session!(admin_user)

        redirect_to(url_from(params[:redirect].presence) || admin_dashboard_path, status: :see_other)
      else
        # invalid request, re-render new
        @admin_user = Admin::User.new

        @admin_user.errors.add(:base, I18n.t("koi.auth.passkey_invalid"))

        respond_to do |format|
          format.html { render(:new, status: :unprocessable_content, locals: { admin_user: }) }
        end
      end
    end

    def destroy
      destroy_admin_sessions!(Koi::Current.admin_user)

      redirect_to new_admin_session_path
    end

    private

    def redirect_authenticated
      redirect_to(admin_dashboard_path, status: :see_other)
    end

    def authenticate_local_admin
      return if admin_signed_in? || !Rails.env.development?

      @admin_user = Admin::User.find_by(email: [
        ENV.fetch("EMAIL", nil),
        "#{ENV.fetch('USER', nil)}@katalyst.com.au",
      ].compact)

      return if admin_user.nil?

      create_admin_session!(admin_user)

      flash.delete(:redirect) if (redirect = flash[:redirect])

      redirect_to(redirect || admin_dashboard_path, status: :see_other)
    end

    def session_params
      params.expect(admin: %i[response])
    end
  end
end
