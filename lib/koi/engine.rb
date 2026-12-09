# frozen_string_literal: true

require "importmap-rails"
require "katalyst/content"
require "katalyst-govuk-formbuilder"
require "katalyst/navigation"
require "katalyst/tables"
require "jwt"
require "lexxy"
require "pagy"
require "rotp"
require "rqrcode"
require "stimulus-rails"
require "turbo-rails"
require "useragent"
require "webauthn"

module Koi
  class Engine < ::Rails::Engine
    engine_name "koi"
    isolate_namespace Koi
    config.paths.add("lib", autoload_once: true, exclude: %w[lib/generators lib/tasks])

    config.generators do |g|
      g.test_framework :rspec
      g.fixture_replacement :factory_bot
      g.factory_bot dir: "spec/factories"
    end

    initializer "koi.autoload", before: :setup_once_autoloader do
      %w[lib/katalyst-koi.rb lib/generators lib/tasks].each do |path|
        Rails.autoloaders.once.ignore File.expand_path(root.join(path))
      end
    end

    initializer "koi.assets" do |app|
      app.config.after_initialize do |_|
        if app.config.respond_to?(:assets)
          app.config.assets.precompile += %w(katalyst/koi.js)
        end
      end
    end

    # Rails 8.0/8.1 shim for allowing flipper swapping between lexxy/trix
    # Rails 8.2 will introduce action_text.editors, not yet implemented.
    initializer "koi.actiontext.initialize", after: "lexxy.initialize" do |app|
      # disable lexxy injection in favour of Koi injection
      app.config.lexxy.override_action_text_defaults = false

      # Capture ActionText defaults (trix) once
      ActionText.capture_action_text_defaults

      # Based on Lexxy::Engine's 'lexxy.initialize'
      app.config.to_prepare do
        ::ActionText::TagHelper.prepend(ActionText::TagHelper)
        ::ActionView::Helpers::FormHelper.prepend(ActionText::FormHelper)
        ::ActionView::Helpers::FormBuilder.prepend(ActionText::FormBuilder)
        ::ActionView::Helpers::Tags::ActionText.prepend(ActionText::ActionTextTag)

        # Record which editor wrote each rich text, including copies
        ActiveSupport.on_load(:action_text_rich_text) { prepend ActionText::RichText }
        ::Katalyst::Content::DuplicatesRichText::DupRichText.prepend(ActionText::DupRichText)

        # Install Koi's stubs.
        # In Rails 8.2 this should be replaced by action_text.editors
        ActionText.override_action_text_defaults
      end
    end

    initializer "koi.config" do |app|
      Koi.config.load(app)

      # Constructing providers and members validates the trust config, so a
      # config error fails the deploy rather than a partner's exchange.
      app.config.to_prepare do
        Koi::Identity.providers
        Koi::Identity.members
      end
    end

    initializer "koi.content" do
      Katalyst::Content.config.base_controller  = "Admin::ApplicationController"
      Katalyst::Content.config.errors_component = "Koi::Content::Editor::ErrorsComponent"
    end

    initializer "koi.deprecator" do |app|
      app.deprecators[:koi] = Koi.deprecator
    end

    initializer "koi.factories", after: "factory_bot.set_factory_paths" do
      FactoryBot.definition_file_paths << root.join("spec/factories") if defined?(FactoryBot)
    end

    initializer "koi.importmap", before: "importmap" do |app|
      app.config.importmap.paths << root.join("config/importmap.rb")
      app.config.importmap.cache_sweepers << root.join("app/assets/builds")
    end

    initializer "koi.middleware" do |app|
      app.middleware.use Koi::Middleware::AdminAuthentication
      app.middleware.use ::ActionDispatch::Static, root.join("public").to_s
      app.middleware.insert_before Rack::Sendfile, Koi::Middleware::UrlRedirect
    end

    initializer "koi.navigation" do
      Katalyst::Navigation.config.base_controller  = "Admin::ApplicationController"
      Katalyst::Navigation.config.errors_component = "Koi::Navigation::Editor::ErrorsComponent"
    end

    initializer "koi.pagination" do
      if Pagy::I18n.respond_to?(:pathnames)
        Pagy::I18n.pathnames << root.join("config/locales/pagy")
      else
        # @deprecated support for Pagy <43
        Pagy::I18n.load(locale: "en", filepath: root.join("config/locales/pagy/en.yml"))
      end
    end

    initializer "koi.views" do
      ActiveSupport.on_load(:action_view) do
        # Workaround for de-duplicating nested module paths for admin controllers
        # https://github.com/rails/rails/issues/50916
        ActionView::AbstractRenderer::ObjectRendering.define_method(
          :merge_prefix_into_object_path,
          Koi::Extensions::ObjectRendering.instance_method(:merge_prefix_into_object_path),
        )
      end
    end
  end
end
