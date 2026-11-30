# frozen_string_literal: true

require "capybara/rspec"
require "capybara/cuprite"
require "support/test_app"

Capybara.app = TestApp
Capybara.server = :puma, { Silent: true }
Capybara.default_max_wait_time = 3

Capybara.register_driver(:cuprite) do |app|
  Capybara::Cuprite::Driver.new(app, headless: true, window_size: [1280, 900], process_timeout: 30,
                                     browser_options: { "no-sandbox" => nil })
end
Capybara.default_driver = :cuprite
Capybara.javascript_driver = :cuprite

MODAL = "#moderntw-confirm-modal"

RSpec.describe "Confirm modal", type: :feature do
  around do |example|
    original = ModerntwConfirms.configuration
    ModerntwConfirms.configuration = ModerntwConfirms::Configuration.new
    example.run
    ModerntwConfirms.configuration = original
  end

  before do
    PagesController::HITS.clear
    open_page
  end

  def open_page(query = "")
    visit "/#{query}"
    expect(page).to have_css("#wrapper")
    sleep 0.3 # the script starts just after the page has loaded
  end

  # A CSS variable on the modal, as [r, g, b].
  def modal_color(name)
    page.evaluate_script(<<~JS)
      (() => {
        const modal = document.querySelector("#{MODAL}");
        const probe = document.createElement("div");
        probe.style.color = getComputedStyle(modal).getPropertyValue("#{name}");
        modal.appendChild(probe);
        const canvas = document.createElement("canvas");
        const context = canvas.getContext("2d");
        context.fillStyle = getComputedStyle(probe).color;
        context.fillRect(0, 0, 1, 1);
        probe.remove();
        return Array.from(context.getImageData(0, 0, 1, 1).data).slice(0, 3);
      })()
    JS
  end

  def applied_theme
    find(MODAL)["data-theme-applied"]
  end

  def hits
    all("#hits li").map(&:text)
  end

  def title
    find("#{MODAL} [data-modal-title]").text
  end

  def confirm
    find("#{MODAL} [data-modal-confirm]").click
    expect(page).to have_no_css(MODAL, visible: :visible)
  end

  def cancel
    find("#{MODAL} [data-modal-cancel]").click
    expect(page).to have_no_css(MODAL, visible: :visible)
  end

  def focused
    page.evaluate_script(<<~JS)
      document.activeElement.hasAttribute("data-modal-confirm") ? "confirm" :
        document.activeElement.hasAttribute("data-modal-cancel") ? "cancel" : document.activeElement.tagName
    JS
  end

  it "is hidden until something asks for confirmation" do
    expect(page).to have_no_css(MODAL, visible: :visible)
  end

  describe "a link with data-turbo-method" do
    it "goes ahead after confirming" do
      click_link "delete-link"
      expect(page).to have_css(MODAL, visible: :visible)
      expect(find("#{MODAL} [data-modal-message]").text).to eq("Delete this item?")

      confirm

      expect(page).to have_css("#hits li", text: "DELETE 1")
    end

    it "does nothing after cancelling" do
      click_link "delete-link"
      cancel
      sleep 0.3

      expect(hits).to be_empty
    end

    it "is cancelled by Escape" do
      click_link "delete-link"
      expect(page).to have_css(MODAL, visible: :visible)
      find("body").send_keys(:escape)

      expect(page).to have_no_css(MODAL, visible: :visible)
      expect(hits).to be_empty
    end
  end

  describe "a submit button with the confirm on it" do
    it "submits its form once after confirming" do
      click_button "remove-button"
      expect(page).to have_css(MODAL, visible: :visible)
      confirm

      expect(page).to have_css("#hits li", text: "DELETE 2")
      expect(hits.size).to eq(1)
      expect(page).to have_no_css(MODAL, visible: :visible)
    end
  end

  describe "a form with the confirm on the form tag" do
    it "does not ask when a field is clicked" do
      find("#name-field").click
      sleep 0.3

      expect(page).to have_no_css(MODAL, visible: :visible)
    end

    it "asks once when submitted and sends the field values" do
      fill_in "name-field", with: "abc"
      click_button "save-button"
      expect(page).to have_css(MODAL, visible: :visible)
      confirm

      expect(page).to have_css("#hits li", text: "PATCH 3 abc")
      expect(hits.size).to eq(1)
      expect(page).to have_no_css(MODAL, visible: :visible)
    end

    it "asks when Enter is pressed in a field" do
      find("#name-field").send_keys("abc", :enter)

      expect(page).to have_css(MODAL, visible: :visible)
      cancel
      expect(hits).to be_empty
    end

    it "asks once when submitted from code with requestSubmit()" do
      click_button "filter-button"
      expect(page).to have_css(MODAL, visible: :visible)
      confirm

      expect(page).to have_css("#hits li", text: "PATCH 4")
      sleep 0.5
      expect(page).to have_no_css(MODAL, visible: :visible)
      expect(hits.size).to eq(1)
    end
  end

  describe "danger styling" do
    it "is used for a message with a word like delete" do
      click_link "delete-link"

      expect(title).to eq("Are you absolutely sure?")
      expect(find(MODAL)["data-variant"]).to eq("danger")
      expect(modal_color("--mtc-tone")).to eq([220, 38, 38])
    end

    it "is not triggered by words that only contain one, like dropdown or preset" do
      click_link "preset-link"

      expect(title).to eq("Confirmation Required")
      expect(find(MODAL)["data-variant"]).to eq("default")
      expect(modal_color("--mtc-tone")).to eq([37, 99, 235])
    end

    it "is not guessed for a message in another language" do
      click_link "romanian-link"

      expect(title).to eq("Confirmation Required")
    end

    it "can be asked for with data-moderntw-variant" do
      click_link "romanian-danger-link"

      expect(title).to eq("Are you absolutely sure?")
    end

    it "can be turned off with data-moderntw-variant" do
      click_link "calm-delete-link"

      expect(title).to eq("Confirmation Required")
    end

    it "takes its titles from the partial" do
      page.execute_script(<<~JS)
        const title = document.querySelector("#{MODAL} [data-modal-title]");
        title.setAttribute("data-title-danger", "Esti sigur?");
      JS
      click_link "delete-link"

      expect(title).to eq("Esti sigur?")
    end
  end

  describe "focus" do
    it "starts on Cancel for a dangerous action, so Enter does not carry it out" do
      click_link "delete-link"
      expect(page).to have_css(MODAL, visible: :visible)
      sleep 0.2

      expect(focused).to eq("cancel")
    end

    it "starts on Confirm otherwise" do
      click_link "preset-link"
      expect(page).to have_css(MODAL, visible: :visible)
      sleep 0.2

      expect(focused).to eq("confirm")
    end
  end
  describe "closing" do
    it "cancels on a click outside the panel" do
      click_link "delete-link"
      expect(page).to have_css(MODAL, visible: :visible)
      sleep 0.4
      page.driver.browser.mouse.click(x: 10, y: 10)

      expect(page).to have_no_css(MODAL, visible: :visible)
      expect(hits).to be_empty
    end

    it "does not cancel on a click inside the panel" do
      click_link "delete-link"
      expect(page).to have_css(MODAL, visible: :visible)
      find("#{MODAL} [data-modal-message]").click
      sleep 0.5

      expect(page).to have_css(MODAL, visible: :visible)
    end
  end

  describe "wording set on the element" do
    it "replaces the title and both button labels" do
      click_link "worded-link"

      expect(title).to eq("Send invoice")
      expect(find("#{MODAL} [data-modal-confirm]").text).to eq("Send")
      expect(find("#{MODAL} [data-modal-cancel]").text).to eq("Not yet")
    end

    it "does not leak into the next confirm" do
      click_link "worded-link"
      cancel
      click_link "preset-link"

      expect(title).to eq("Confirmation Required")
      expect(find("#{MODAL} [data-modal-confirm]").text).to eq("Confirm")
      expect(find("#{MODAL} [data-modal-cancel]").text).to eq("Cancel")
    end
  end

  describe "ModerntwConfirms.confirm" do
    def ask(options)
      page.execute_script(<<~JS)
        ModerntwConfirms.confirm("Really archive?", #{options})
          .then((ok) => { document.getElementById("api-result").textContent = String(ok); });
      JS
      expect(page).to have_css(MODAL, visible: :visible)
    end

    it "resolves true after confirming" do
      ask('{ title: "Archive", confirmText: "Archive it" }')
      expect(title).to eq("Archive")
      expect(find("#{MODAL} [data-modal-confirm]").text).to eq("Archive it")
      confirm

      expect(page).to have_css("#api-result", text: "true")
    end

    it "resolves false after cancelling" do
      ask('{ variant: "danger" }')
      expect(find(MODAL)["data-variant"]).to eq("danger")
      cancel

      expect(page).to have_css("#api-result", text: "false")
    end
  end

  describe "theme" do
    it "is light on a light page" do
      click_link "preset-link"

      expect(applied_theme).to eq("light")
      expect(modal_color("--mtc-surface")).to eq([255, 255, 255])
    end

    it "is dark on a dark page, with the panel tinted like the page" do
      open_page("?bg=dark")
      click_link "preset-link"

      expect(applied_theme).to eq("dark")
      red, green, blue = modal_color("--mtc-surface")
      expect([red, green, blue]).to all(be < 80)
      expect(blue).to be > red # the page is a blue-grey, and so is the panel
    end

    it "can be pinned to dark on a light page" do
      ModerntwConfirms.config.theme = :dark
      open_page
      click_link "preset-link"

      expect(applied_theme).to eq("dark")
    end

    it "can be pinned to light on a dark page" do
      ModerntwConfirms.config.theme = :light
      open_page("?bg=dark")
      click_link "preset-link"

      expect(applied_theme).to eq("light")
      expect(modal_color("--mtc-surface")).to eq([255, 255, 255])
    end
  end

  describe "confirm button colour" do
    it "copies a filled button that was clicked" do
      click_button "indigo-button"

      expect(modal_color("--mtc-tone")).to eq([79, 70, 229])
      expect(modal_color("--mtc-on-tone")).to eq([255, 255, 255])
    end

    it "uses dark text on a light colour" do
      click_button "yellow-button"

      expect(modal_color("--mtc-tone")).to eq([250, 204, 21])
      expect(modal_color("--mtc-on-tone")).to eq([17, 24, 39])
    end

    it "ignores a button that barely stands out from the page" do
      click_button "grey-button"

      expect(modal_color("--mtc-tone")).to eq([37, 99, 235])
    end

    it "does not carry over to the next confirm" do
      click_button "indigo-button"
      cancel
      click_link "preset-link"

      expect(modal_color("--mtc-tone")).to eq([37, 99, 235])
    end

    it "answers the first confirm when a second is asked for while it closes" do
      page.execute_script(<<~JS)
        window.answers = [];
        ModerntwConfirms.confirm("First?").then((ok) => window.answers.push(["first", ok]));
      JS
      expect(page).to have_css(MODAL, visible: :visible)
      page.execute_script(<<~JS)
        document.querySelector("#{MODAL} [data-modal-confirm]").click();
        ModerntwConfirms.confirm("Second?").then((ok) => window.answers.push(["second", ok]));
      JS

      expect(find("#{MODAL} [data-modal-message]").text).to eq("Second?")
      sleep 0.5
      expect(page).to have_css(MODAL, visible: :visible)
      expect(page.evaluate_script("window.answers")).to eq([["first", true]])
    end

    it "stays red for a dangerous action started from a button that is not red" do
      click_button "black-delete-button"

      expect(modal_color("--mtc-tone")).to eq([220, 38, 38])
    end

    it "copies the red of a red delete button" do
      click_button "red-delete-button"

      expect(modal_color("--mtc-tone")).to eq([185, 28, 28])
    end

    it "falls back to the app's --color-primary" do
      open_page("?primary=1")
      click_link "preset-link"

      expect(modal_color("--mtc-tone")).to eq([124, 58, 237])
    end

    it "is fixed by accent_color and danger_color" do
      ModerntwConfirms.configure do |config|
        config.accent_color = "#0f766e"
        config.danger_color = "#9f1239"
      end
      open_page("?primary=1")

      click_button "indigo-button"
      expect(modal_color("--mtc-tone")).to eq([15, 118, 110])
      cancel

      click_button "red-delete-button"
      expect(modal_color("--mtc-tone")).to eq([159, 18, 57])
    end
  end

  describe "a partial copied from 1.1.1" do
    before { open_page("?partial=legacy") }

    it "still confirms and cancels" do
      click_link "delete-link"
      cancel
      expect(hits).to be_empty

      click_link "delete-link"
      confirm
      expect(page).to have_css("#hits li", text: "DELETE 1")
    end

    it "still switches its Tailwind classes for dangerous actions" do
      click_link "delete-link"
      expect(find("#{MODAL} [data-modal-confirm]")[:class]).to include("bg-red-600")
      expect(find("#{MODAL} [data-modal-icon-wrapper]")[:class]).to include("bg-red-50")
      cancel

      click_link "preset-link"
      expect(find("#{MODAL} [data-modal-confirm]")[:class]).to include("bg-blue-600")
      expect(find("#{MODAL} [data-modal-icon-wrapper]")[:class]).to include("bg-blue-50")
    end

    it "is left unthemed" do
      click_button "indigo-button"

      expect(find(MODAL)["data-theme-applied"]).to be_nil
    end
  end
end
