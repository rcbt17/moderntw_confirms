# frozen_string_literal: true

require_relative "moderntw_confirms/version"
require_relative "moderntw_confirms/engine" if defined?(Rails)

module ModerntwConfirms
  class Error < StandardError; end

  class Configuration
    # Kept so that initializers written for 1.1.1 and earlier still load.
    # Nothing reads these: the modal's classes live in the partial, which is
    # the only place Tailwind looks for them.
    UNUSED_OPTIONS = %i[backdrop_class modal_class confirm_button_class cancel_button_class].freeze
    OPTIONS = (%i[enable_on_mobile theme accent_color danger_color] + UNUSED_OPTIONS).freeze
    THEMES = %i[auto light dark].freeze

    # What a CSS colour can be made of. Keeps a stray ";" or "}" from a
    # typo out of the <style> block the partial writes.
    COLOR_FORMAT = %r{\A[\w\s#%.,()/+-]+\z}

    attr_accessor :enable_on_mobile
    attr_reader :theme, :accent_color, :danger_color, *UNUSED_OPTIONS

    def initialize
      @theme = :auto
      @accent_color = nil
      @danger_color = nil
      @backdrop_class = "bg-black bg-opacity-50"
      @modal_class = "bg-white rounded-lg shadow-xl"
      @confirm_button_class = "bg-blue-500 hover:bg-blue-600 text-white font-semibold py-2 px-4 rounded"
      @cancel_button_class = "bg-gray-300 hover:bg-gray-400 text-gray-800 font-semibold py-2 px-4 rounded"
      @enable_on_mobile = false
    end

    UNUSED_OPTIONS.each do |name|
      define_method("#{name}=") do |value|
        Configuration.warn_about_unused_options
        instance_variable_set("@#{name}", value)
      end
    end

    # :auto follows the page, :light and :dark pin the modal to one look.
    def theme=(value)
      theme = value.to_s.to_sym
      unless THEMES.include?(theme)
        raise ArgumentError, "theme must be one of #{THEMES.map(&:inspect).join(", ")}, got #{value.inspect}"
      end

      @theme = theme
    end

    # A CSS colour such as "#4f46e5" or "oklch(0.51 0.23 277)". nil or :auto
    # lets the script pick a colour from the page.
    def accent_color=(value)
      @accent_color = color(value, :accent_color)
    end

    def danger_color=(value)
      @danger_color = color(value, :danger_color)
    end

    # Declarations for the <style> block in the partial. Empty when both
    # colours are automatic.
    def css_variables
      [["--moderntw-accent", accent_color], ["--moderntw-danger", danger_color]]
        .select { |_, value| value }
        .map { |name, value| "#{name}: #{value};" }
        .join(" ")
    end

    # config[:enable_on_mobile], the form used before 1.1.1.
    def [](key)
      public_send(option_name(key))
    end

    def []=(key, value)
      public_send("#{option_name(key)}=", value)
    end

    def self.warn_about_unused_options
      return if @warned

      @warned = true
      warn "moderntw_confirms: #{UNUSED_OPTIONS.join(", ")} have no effect and will be " \
           "removed in 2.0. Change the classes in " \
           "app/views/shared/_moderntw_confirms_modal.html.erb and delete these " \
           "options from config/initializers/moderntw_confirms.rb."
    end

    private

    def color(value, option)
      return nil if value.nil? || value.to_s == "auto"

      css = value.to_s.strip
      return css if css.match?(COLOR_FORMAT)

      raise ArgumentError, "#{option} must be a CSS colour, got #{value.inspect}"
    end

    def option_name(key)
      name = key.to_sym
      return name if OPTIONS.include?(name)

      raise ArgumentError, "unknown moderntw_confirms option: #{key.inspect}"
    end
  end

  class << self
    attr_writer :configuration

    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield configuration
    end

    alias config configuration
  end
end
