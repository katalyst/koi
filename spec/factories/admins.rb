# frozen_string_literal: true

FactoryBot.define do
  factory :admin_user, aliases: %i[admin], class: "Admin::User" do
    email { Faker::Internet.email }
    name { Faker::Name.name }
  end
end
