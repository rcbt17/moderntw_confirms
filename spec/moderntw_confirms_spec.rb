# frozen_string_literal: true

RSpec.describe ModerntwConfirms do
  around do |example|
    original = described_class.configuration
    described_class.configuration = ModerntwConfirms::Configuration.new
    example.run
    described_class.configuration = original
  end

  it "has a version number" do
    expect(ModerntwConfirms::VERSION).not_to be_nil
  end

  it "uses the native dialog on phones by default" do
    expect(described_class.config.enable_on_mobile).to be(false)
  end

  it "is configured with accessors" do
    described_class.configure { |config| config.enable_on_mobile = true }

    expect(described_class.config.enable_on_mobile).to be(true)
  end

  it "still accepts the hash form used before 1.1.1" do
    described_class.configure { |config| config[:enable_on_mobile] = true }

    expect(described_class.config[:enable_on_mobile]).to be(true)
    expect(described_class.config["enable_on_mobile"]).to be(true)
  end

  it "rejects options it does not know" do
    expect { described_class.config[:nope] = 1 }.to raise_error(ArgumentError, /unknown moderntw_confirms option/)
    expect { described_class.config[:nope] }.to raise_error(ArgumentError)
  end

  describe "class options that the modal never used" do
    before { ModerntwConfirms::Configuration.instance_variable_set(:@warned, false) }

    it "keeps them assignable and says once that they do nothing" do
      expect do
        described_class.configure do |config|
          config.backdrop_class = "bg-black/50"
          config.modal_class = "rounded-3xl"
          config[:confirm_button_class] = "bg-indigo-600"
        end
      end.to output(/have no effect/).to_stderr

      expect(described_class.config.backdrop_class).to eq("bg-black/50")
      expect { described_class.config.cancel_button_class = "x" }.not_to output.to_stderr
    end
  end
end
