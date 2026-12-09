# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Koi header components" do # rubocop:disable RSpec/DescribeClass
  let(:banner) { build(:banner) }

  {
    Koi::HeaderComponent        => -> { { title: "Banners" } },
    Koi::Header::IndexComponent => -> { { model: Banner } },
    Koi::Header::NewComponent   => -> { { model: Banner } },
    Koi::Header::ShowComponent  => -> { { resource: banner } },
    Koi::Header::EditComponent  => -> { { resource: banner } },
  }.each do |component, args|
    it "warns once that #{component} is deprecated" do
      messages = koi_deprecations { component.new(**instance_exec(&args)) }

      expect(messages).to contain_exactly(a_string_including(component.name, "Koi 6.0", "content_for(:header)"))
    end
  end
end
