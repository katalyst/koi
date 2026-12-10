# frozen_string_literal: true

# Describe your gem and declare its dependencies:
Gem::Specification.new do |s|
  s.name     = "katalyst-koi"
  s.version  = "6.0.0.alpha.1"
  s.authors  = ["Katalyst Interactive"]
  s.email    = ["developers@katalyst.com.au"]
  s.summary  = "Koi CMS admin framework"
  s.homepage = "https://github.com/katalyst/koi"
  s.license  = "MIT"

  s.required_ruby_version = ">= 4.0"

  s.files = Dir["{app,config,db,lib}/**/*", "spec/factories/**/*", "MIT-LICENSE", "README.md"]
              .grep_v(%r{^lib/tasks})

  s.metadata["rubygems_mfa_required"] = "true"

  s.add_dependency "rails", ">= 8.1"

  # Import maps for ES6 JS
  s.add_dependency "importmap-rails", ">= 2.2"

  # Hotwire JS dependencies
  s.add_dependency "stimulus-rails", ">= 1.3"
  s.add_dependency "turbo-rails", ">= 2.0"

  # Authorization
  s.add_dependency "bcrypt", ">= 3.1"
  s.add_dependency "jwt", ">= 3.4"
  s.add_dependency "rotp", ">= 6.4"
  s.add_dependency "rqrcode", ">= 3.2"
  s.add_dependency "useragent", ">= 0.16"
  s.add_dependency "webauthn", ">= 3.5"

  # Third party libraries for admin pages
  s.add_dependency "lexxy", ">= 1.0"
  s.add_dependency "pagy", ">= 43.8"
  s.add_dependency "view_component", ">= 4.25"

  # Katalyst libraries
  s.add_dependency "katalyst-content", ">= 3.3"
  s.add_dependency "katalyst-govuk-formbuilder", ">= 2.0"
  s.add_dependency "katalyst-html-attributes", ">= 1.1"
  s.add_dependency "katalyst-navigation", ">= 2.1"
  s.add_dependency "katalyst-tables", ">= 3.16"
end
