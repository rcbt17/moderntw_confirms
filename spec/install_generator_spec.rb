# frozen_string_literal: true

require "fileutils"
require "tmpdir"
require "rails/generators"
require "generators/moderntw_confirms/install/install_generator"

RSpec.describe ModerntwConfirms::Generators::InstallGenerator do
  let(:app) { Dir.mktmpdir("moderntw_confirms") }

  after { FileUtils.remove_entry(app) }

  def write(path, content = "")
    full = File.join(app, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, content)
  end

  def read(path)
    File.read(File.join(app, path))
  end

  def run_generator
    original = $stdout
    $stdout = StringIO.new
    described_class.start([], destination_root: app)
    $stdout.string
  ensure
    $stdout = original
  end

  def layout
    write "app/views/layouts/application.html.erb", "<html>\n  <body>\n    <%= yield %>\n  </body>\n</html>\n"
  end

  context "with importmap and Stimulus" do
    before do
      layout
      write "config/importmap.rb", %(pin "application"\n)
      write "app/javascript/application.js", %(import "controllers"\n)
      write "app/javascript/controllers/index.js", %(import { application } from "controllers/application"\n)
    end

    it "pins and imports the script" do
      run_generator

      expect(read("config/importmap.rb")).to include('pin "moderntw_confirms", to: "moderntw_confirms.js"')
      expect(read("app/javascript/application.js")).to include('import "moderntw_confirms"')
    end

    it "leaves the Stimulus controllers alone" do
      before = read("app/javascript/controllers/index.js")
      run_generator

      expect(read("app/javascript/controllers/index.js")).to eq(before)
      expect(read("config/importmap.rb")).not_to include("confirm_modal_controller")
    end

    it "copies the partial, the initializer and the render line" do
      run_generator

      expect(read("app/views/shared/_moderntw_confirms_modal.html.erb")).to include('id="moderntw-confirm-modal"')
      expect(read("config/initializers/moderntw_confirms.rb")).to include("enable_on_mobile")
      expect(read("app/views/layouts/application.html.erb"))
        .to match(%r{render 'shared/moderntw_confirms_modal' %>\n\s*</body>})
    end

    it "changes nothing when run twice" do
      run_generator
      first = %w[config/importmap.rb app/javascript/application.js app/views/layouts/application.html.erb].map do |f|
        read(f)
      end
      run_generator
      second = %w[config/importmap.rb app/javascript/application.js app/views/layouts/application.html.erb].map do |f|
        read(f)
      end

      expect(second).to eq(first)
    end
  end

  context "with a JavaScript bundler" do
    before do
      layout
      write "package.json", "{}"
      write "app/javascript/application.js", %(import "@hotwired/turbo-rails"\n)
    end

    it "copies the script into the app and imports it by path" do
      output = run_generator

      expect(read("app/javascript/moderntw_confirms.js")).to eq(File.read(described_class::SCRIPT))
      expect(read("app/javascript/application.js")).to include('import "./moderntw_confirms"')
      expect(output).to include("copied to app/javascript/moderntw_confirms.js")
    end
  end

  context "with Webpacker" do
    before do
      layout
      write "app/javascript/packs/application.js", ""
    end

    it "imports the copied script from the pack" do
      run_generator

      expect(File).to exist(File.join(app, "app/javascript/moderntw_confirms.js"))
      expect(read("app/javascript/packs/application.js")).to include('import "../moderntw_confirms"')
    end
  end

  context "with Sprockets" do
    before do
      layout
      write "app/assets/javascripts/application.js", "//= require_tree .\n"
    end

    it "requires the script" do
      run_generator

      expect(read("app/assets/javascripts/application.js")).to include("//= require moderntw_confirms")
    end
  end

  context "when nothing is recognised" do
    it "finishes and says what to do by hand" do
      output = run_generator

      expect(output).to include("No JavaScript entry point was found")
      expect(output).to include("app/views/layouts/application.html.erb was not found")
      expect(File).to exist(File.join(app, "app/views/shared/_moderntw_confirms_modal.html.erb"))
    end
  end
end
