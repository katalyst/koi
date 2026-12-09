# frozen_string_literal: true

require "rails_helper"

RSpec.describe Koi::Tables::TableComponent do
  it "warns that it is deprecated" do
    messages = koi_deprecations { described_class.new(collection: Banner.all) }

    expect(messages).to contain_exactly(a_string_including("Koi::Tables::TableComponent", "Koi 6.0"))
  end

  it "does not warn for Koi::TableComponent" do
    expect(koi_deprecations { Koi::TableComponent.new(collection: Banner.all) }).to be_empty
  end
end
