# frozen_string_literal: true

module Koi
  module Test
    module RequestHelpers
      # Sign in by setting the signed cookie Koi sets on login.
      def sign_in_admin(admin = create(:admin_user))
        jar                           = ActionDispatch::TestRequest.create.cookie_jar
        jar.signed[:admin_session_id] = admin.sessions.create!.id
        cookies["admin_session_id"]   = jar[:admin_session_id]
        admin
      end

      # Sign out by removing the admin's session cookie
      def sign_out_admin
        cookies.delete("admin_session_id")
      end

      def admin_bearer_token_headers(admin = create(:admin_user))
        token = admin.device_authorizations.create!(attributes_for(:admin_device_authorization))
                  .generate_token_for(:api_access)
        { "Authorization" => "Bearer #{token}" }
      end
    end
  end
end
