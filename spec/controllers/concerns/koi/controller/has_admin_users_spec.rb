# frozen_string_literal: true

require "rails_helper"

RSpec.describe Koi::Controller::HasAdminUsers do
  include ActiveSupport::Testing::TimeHelpers

  subject(:controller) { Admin::ProfilesController.new }

  after do
    Koi::Current.reset
  end

  describe "#current_admin_user" do
    let(:admin) { build(:admin_user) }

    before do
      Koi::Current.session = admin.sessions.new
    end

    it "returns the current admin user" do
      expect(controller.current_admin_user).to eq(admin)
    end
  end

  describe "#resume_admin_session" do
    let(:session) { create(:admin_session) }

    before do
      controller.request                                      = ActionDispatch::TestRequest.create
      controller.request.cookie_jar.signed[:admin_session_id] = session.id
    end

    it "resumes the session named by the cookie" do
      expect(controller.resume_admin_session).to eq(session)
    end

    it "does not resume a session unused for more than 30 days" do
      travel 31.days

      expect(controller.resume_admin_session).to be_nil
    end

    it "records that the session was used" do
      travel 2.hours

      expect { controller.resume_admin_session }
        .to(change { session.reload.updated_at }.to(be_within(1.minute).of(Time.current)))
    end
  end
end
