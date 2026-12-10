# frozen_string_literal: true

require "rails_helper"

RSpec.describe Koi::Controller::HasAdminUsers do
  subject(:controller) { Admin::ProfilesController.new }

  let(:admin) { build(:admin_user) }

  before do
    Koi::Current.session = admin.sessions.new
  end

  after do
    Koi::Current.reset
  end

  describe "#current_admin_user" do
    it "returns the current admin user" do
      expect(controller.current_admin_user).to eq(admin)
    end
  end
end
