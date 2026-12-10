# frozen_string_literal: true

module Koi
  class PagyNavComponent < Katalyst::Tables::PagyNavComponent
    private

    # Pagy has no option for extra nav attributes, so attach the pagy-nav
    # controller (keyboard paging shortcuts) to the rendered nav element.
    def render_nav
      super.sub("<nav ", %(<nav data-controller="pagy-nav" ))
    end
  end
end
