# frozen_string_literal: true

RSpec.shared_context "with admin bearer token" do
  let(:headers) { admin_bearer_token_headers }

  before { sign_out_admin }
end

RSpec.shared_context "with role bearer token" do
  let(:role_authorization) { create(:admin_device_authorization, :admin_role) }
  let(:headers) { { "Authorization" => "Bearer #{role_authorization.generate_token_for(:api_access)}" } }

  before { sign_out_admin }
end
