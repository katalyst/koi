# frozen_string_literal: true

RSpec.configure do |config|
  config.prepend_before(type: :view) do |view|
    next unless view.id.include?("spec/views/admin")

    controller.class.default_form_builder(Koi::FormBuilder)
    controller.extend(Koi::Test::ViewHelpers)
  end

  config.include Koi::Test::RequestHelpers, type: :request
  config.include Koi::Test::SystemHelpers, type: :system
end

# Deprecated approach, prefer a targeted call to `sign_in_admin(admin)`
# or use `before { sign_in_admin }`.
RSpec.shared_context "with admin session" do
  before { respond_to?(:admin) ? sign_in_admin(admin) : sign_in_admin }
end

RSpec.shared_examples "requires admin" do
  it "redirects to admin login" do
    sign_out_admin
    action
    expect(response).to have_http_status(:see_other).and(redirect_to(new_admin_session_path))
  end
end
