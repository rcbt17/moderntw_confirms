# frozen_string_literal: true

require_relative "lib/moderntw_confirms/version"

Gem::Specification.new do |spec|
  spec.name = "moderntw_confirms"
  spec.version = ModerntwConfirms::VERSION
  spec.authors = ["Robin Ciubotaru"]
  spec.email = ["robinciubotaru17@gmail.com"]

  spec.summary = "Replace browser confirm dialogs with modern Tailwind CSS modals in Rails"
  spec.description = "Shows a Tailwind CSS modal in place of the browser confirm dialog for data-turbo-confirm " \
                     "and data-confirm. The modal follows the page's light or dark look and can take its " \
                     "button colour from the button that was clicked."
  spec.homepage = "https://github.com/rcbt17/moderntw_confirms"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/rcbt17/moderntw_confirms"
  spec.metadata["changelog_uri"] = "https://github.com/rcbt17/moderntw_confirms/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "https://github.com/rcbt17/moderntw_confirms/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        (f == "demo.gif") ||
        f.start_with?(*%w[bin/ test/ spec/ features/ .git .github appveyor Gemfile])
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  spec.add_dependency "railties", ">= 6.1"
end
