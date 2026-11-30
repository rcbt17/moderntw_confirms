# frozen_string_literal: true

module ModerntwConfirms
  class Engine < ::Rails::Engine
    isolate_namespace ModerntwConfirms

    # Apps without an asset pipeline (API-only, or everything through a
    # bundler) have no config.assets.
    initializer "moderntw_confirms.assets" do |app|
      if app.config.respond_to?(:assets)
        app.config.assets.paths << root.join("vendor", "assets", "javascripts")
        app.config.assets.precompile = Array(app.config.assets.precompile) + %w[moderntw_confirms.js]
      end
    end
  end
end
