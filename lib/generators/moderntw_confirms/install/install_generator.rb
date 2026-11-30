# frozen_string_literal: true

require "rails/generators"

module ModerntwConfirms
  module Generators
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      desc "Copies the confirm modal into the app and loads its JavaScript"

      SCRIPT = File.expand_path("../../../../vendor/assets/javascripts/moderntw_confirms.js", __dir__)
      RENDER_LINE = "<%= render 'shared/moderntw_confirms_modal' %>"

      IMPORTMAP = "config/importmap.rb"
      IMPORTMAP_ENTRY = "app/javascript/application.js"
      WEBPACKER_ENTRY = "app/javascript/packs/application.js"
      BUNDLER_ENTRY = "app/javascript/application.js"
      SPROCKETS_ENTRY = "app/assets/javascripts/application.js"
      LAYOUT = "app/views/layouts/application.html.erb"

      def install_javascript
        if app_file?(IMPORTMAP) && app_file?(IMPORTMAP_ENTRY)
          install_with_importmap
        elsif app_file?(WEBPACKER_ENTRY)
          install_with_bundler(WEBPACKER_ENTRY, 'import "../moderntw_confirms"')
        elsif app_file?("package.json") && app_file?(BUNDLER_ENTRY)
          install_with_bundler(BUNDLER_ENTRY, 'import "./moderntw_confirms"')
        elsif app_file?(SPROCKETS_ENTRY)
          install_with_sprockets
        else
          @javascript_skipped = true
        end
      end

      def copy_modal_partial
        copy_file "_moderntw_confirms_modal.html.erb", "app/views/shared/_moderntw_confirms_modal.html.erb"
      end

      def add_modal_to_layout
        if app_file?(LAYOUT)
          insert_into_file LAYOUT, "  #{RENDER_LINE}\n  ", before: "</body>"
        else
          @layout_skipped = true
        end
      end

      def create_initializer
        template "moderntw_confirms.rb", "config/initializers/moderntw_confirms.rb"
      end

      def show_next_steps
        say ""
        say "moderntw_confirms is installed."
        notes.each { |lines| say "\n#{lines.join("\n")}" }
        say ""
      end

      private

      def app_file?(path)
        File.exist?(File.join(destination_root, path))
      end

      def notes
        [javascript_note, copied_script_note, layout_note, usage_note].compact
      end

      def javascript_note
        return unless @javascript_skipped

        ["No JavaScript entry point was found, so the script was not loaded.",
         "Copy it into your JavaScript folder and import it from your entry point:",
         "  #{SCRIPT}"]
      end

      def copied_script_note
        return unless @copied_script

        ["The script was copied to app/javascript/moderntw_confirms.js because a",
         "bundler cannot read it from the gem. Run this generator again after",
         "upgrading the gem to refresh the copy."]
      end

      def layout_note
        return unless @layout_skipped

        ["#{LAYOUT} was not found.",
         "Add this line before </body> in your layout:",
         "  #{RENDER_LINE}"]
      end

      def usage_note
        ["Tailwind CSS has to be set up in the app. Restart the server, then use",
         "confirms as usual:",
         "",
         '  <%= link_to "Delete", item_path(@item),',
         '        data: { turbo_method: :delete, turbo_confirm: "Delete this item?" } %>']
      end

      def install_with_importmap
        append_to_file IMPORTMAP, <<~RUBY

          pin "moderntw_confirms", to: "moderntw_confirms.js"
        RUBY

        append_to_file IMPORTMAP_ENTRY, <<~JS

          import "moderntw_confirms"
        JS
      end

      # esbuild, Bun, Rollup and Webpack cannot see files inside a gem, so the
      # script is copied next to the app's own JavaScript.
      def install_with_bundler(entry, import_line)
        create_file "app/javascript/moderntw_confirms.js", File.read(SCRIPT)
        append_to_file entry, "\n#{import_line}\n"
        @copied_script = true
      end

      def install_with_sprockets
        append_to_file SPROCKETS_ENTRY, <<~JS

          //= require moderntw_confirms
        JS
      end
    end
  end
end
