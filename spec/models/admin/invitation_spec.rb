# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Invitation do
  include ActiveSupport::Testing::TimeHelpers

  it { is_expected.to belong_to(:admin_user).class_name("Admin::User").required }
  it { is_expected.to belong_to(:created_by).class_name("Admin::User").optional }

  def invitation(*traits, **attributes)
    create(:admin_invitation, *traits, **attributes)
  end

  def sign_in(admin)
    admin.sessions.create!(ip_address: "127.0.0.1", user_agent: "RSpec")
  end

  it "lasts 2 hours from when it is made" do
    freeze_time

    expect(invitation.expires_at).to eq(2.hours.from_now)
  end

  it "records the admin who made it" do
    sender = create(:admin)

    expect(invitation(created_by: sender).created_by).to eq(sender)
  end

  it "names a sender who has since been archived" do
    sender = create(:admin)
    made   = invitation(created_by: sender)

    sender.archive!

    expect(made.reload.created_by).to eq(sender)
  end

  it "has no sender when made from the shell" do
    expect(invitation.created_by).to be_nil
  end

  describe ".find_by_token_for(:sign_in)" do
    it "finds the invitation the token was made for" do
      made = invitation

      expect(described_class.find_by_token_for(:sign_in, made.generate_token_for(:sign_in))).to eq(made)
    end

    it "finds an expired invitation, so its expiry can be told apart from an unknown link" do
      made  = invitation
      token = made.generate_token_for(:sign_in)

      travel 3.hours

      expect(described_class.find_by_token_for(:sign_in, token)).to eq(made)
    end

    it "finds a used invitation" do
      made  = invitation
      token = made.generate_token_for(:sign_in)
      made.consume

      expect(described_class.find_by_token_for(:sign_in, token)).to eq(made)
    end

    it "finds nothing for a tampered token" do
      token = invitation.generate_token_for(:sign_in)

      expect(described_class.find_by_token_for(:sign_in, "#{token}x")).to be_nil
    end

    it "finds nothing for a sign-in token made by the admin user" do
      admin = create(:admin)
      invitation(admin_user: admin)

      expect(described_class.find_by_token_for(:sign_in, admin.generate_token_for(:sign_in))).to be_nil
    end

    it "finds nothing once the invitation is deleted" do
      made  = invitation
      token = made.generate_token_for(:sign_in)
      made.destroy!

      expect(described_class.find_by_token_for(:sign_in, token)).to be_nil
    end
  end

  describe "#status" do
    it "is usable when new" do
      expect(invitation).to have_attributes(status: :usable, usable?: true)
    end

    it "is expired after 2 hours" do
      freeze_time
      made = invitation

      travel 2.hours

      expect(made).to have_attributes(status: :expired, usable?: false)
    end

    it "is used once consumed" do
      expect(invitation(:consumed)).to have_attributes(status: :consumed, usable?: false)
    end

    it "is used rather than expired once consumed and past its expiry" do
      expect(invitation(:consumed, :expired)).to have_attributes(status: :consumed)
    end

    it "is ended when the admin signs in another way" do
      made = invitation

      travel 1.minute
      sign_in(made.admin_user)

      expect(made.reload).to have_attributes(status: :ended, usable?: false)
    end

    it "is ended rather than expired when the admin signed in another way before it expired" do
      made = invitation

      travel 1.minute
      sign_in(made.admin_user)
      travel 2.hours

      expect(made.reload).to have_attributes(status: :ended)
    end

    it "is not usable when its admin can't sign in" do
      made = invitation
      made.admin_user.archive!

      expect(made.reload).not_to be_usable
    end

    it "stays usable when the admin signed in before it was made" do
      admin = create(:admin)
      sign_in(admin)
      travel 1.minute

      expect(invitation(admin_user: admin)).to have_attributes(status: :usable)
    end
  end

  describe "#consume" do
    it "marks a usable invitation as used" do
      made = invitation
      freeze_time

      expect { made.consume }.to change(made, :consumed_at).from(nil).to(Time.current)
    end

    it "returns true when it marks the invitation used" do
      expect(invitation.consume).to be(true)
    end

    it "refuses a second use" do
      made = invitation
      made.consume

      expect(made.consume).to be(false)
    end

    it "refuses an invitation already used elsewhere" do
      made = invitation
      described_class.find(made.id).consume

      expect(made.consume).to be(false)
    end

    it "refuses an expired invitation" do
      made = invitation(:expired)

      aggregate_failures do
        expect(made.consume).to be(false)
        expect(made.reload.consumed_at).to be_nil
      end
    end

    it "refuses an invitation whose admin can no longer sign in" do
      made = invitation
      Admin::User.find(made.admin_user_id).archive!

      aggregate_failures do
        expect(made.consume).to be(false)
        expect(made.reload.consumed_at).to be_nil
      end
    end

    it "refuses an invitation ended by another sign-in" do
      made = invitation
      travel 1.minute
      sign_in(made.admin_user)

      expect(made.consume).to be(false)
    end
  end

  it "is deleted with the admin it is for" do
    made = invitation

    made.admin_user.destroy!

    expect(described_class.exists?(made.id)).to be(false)
  end

  it "loses its sender when the sender is deleted" do
    sender = create(:admin)
    made   = invitation(created_by: sender)

    sender.destroy!

    expect(made.reload.created_by).to be_nil
  end
end
