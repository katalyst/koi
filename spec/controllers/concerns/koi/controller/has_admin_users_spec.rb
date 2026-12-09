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

  describe "#current_admin" do
    it "returns the current admin user" do
      expect(Koi.deprecator.silence { controller.current_admin }).to eq(admin)
    end

    it "warns that it is deprecated" do
      expect(koi_deprecations { controller.current_admin })
        .to contain_exactly(a_string_including("current_admin", "current_admin_user", "Koi 6.0"))
    end
  end

  describe "#current_admin_user" do
    it "does not warn" do
      expect(koi_deprecations { controller.current_admin_user }).to be_empty
    end
  end
end
