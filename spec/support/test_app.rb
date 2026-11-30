# frozen_string_literal: true

# A one-file Rails app for the browser tests. It serves a page with every kind
# of confirm on it, the modal partial as the generator would copy it, Turbo
# from the turbo-rails gem, and the script under test.
#
#   /                 white page
#   /?bg=dark         dark full-screen wrapper inside a transparent <body>
#   /?primary=1       the app publishes --color-primary
#   /?partial=legacy  the partial as 1.1.1 shipped it

require "logger"
require "rails"
require "action_controller/railtie"
require "moderntw_confirms/engine"

GEM_ROOT = File.expand_path("../..", __dir__)
SCRIPT = File.join(GEM_ROOT, "vendor/assets/javascripts/moderntw_confirms.js")
TURBO = File.join(Gem::Specification.find_by_name("turbo-rails").full_gem_path, "app/assets/javascripts/turbo.min.js")

class TestApp < Rails::Application
  config.root = __dir__
  config.eager_load = false
  config.secret_key_base = "moderntw_confirms_test"
  config.hosts.clear
  config.logger = Logger.new(nil)
  config.action_controller.allow_forgery_protection = false

  routes.append do
    root to: "pages#index"
    get "/turbo.js", to: "pages#turbo"
    get "/moderntw_confirms.js", to: "pages#script"
    match "/items/:id", to: "pages#record", via: %i[patch delete]
  end
end

class PagesController < ActionController::Base
  HITS = [] # rubocop:disable Style/MutableConstant

  prepend_view_path File.join(GEM_ROOT, "lib/generators/moderntw_confirms/install/templates")
  prepend_view_path File.join(__dir__, "views")

  # Templates sit at the top of the view paths, not under pages/.
  def self.local_prefixes
    [""]
  end

  def index
    @hits = HITS
    @partial = params[:partial] == "legacy" ? "legacy_modal" : "moderntw_confirms_modal"
    render "page", layout: false
  end

  def record
    HITS << [request.request_method, params[:id], params[:name]].compact.join(" ")
    redirect_to "/", status: :see_other
  end

  def turbo
    send_file TURBO, type: "text/javascript", disposition: "inline"
  end

  def script
    send_file SCRIPT, type: "text/javascript", disposition: "inline"
  end
end

TestApp.initialize!
