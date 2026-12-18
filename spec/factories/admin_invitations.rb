# frozen_string_literal: true

FactoryBot.define do
  factory :admin_invitation, class: "Admin::Invitation" do
    admin_user

    trait :expired do
      created_at { 3.hours.ago }
      expires_at { 1.hour.ago }
    end

    trait :consumed do
      consumed_at { Time.current }
    end
  end
end
