# moderntw_confirms

[![Gem Version](https://badge.fury.io/rb/moderntw_confirms.svg)](https://badge.fury.io/rb/moderntw_confirms)

Replaces the browser's `confirm()` box in a Rails app with a modal styled in Tailwind CSS. It reads the `data-turbo-confirm` and `data-confirm` attributes your views already have, so nothing in them has to change.

The modal follows the page: light on a light page, dark on a dark one, and the confirm button takes the colour of the button that was clicked.

![Demo](demo.gif)

## Requirements

- Ruby 3.0 or newer
- Rails 6.1 or newer
- Tailwind CSS set up in the app. The gem is developed and tested against Tailwind CSS 4.

## Installation

```ruby
gem "moderntw_confirms"
```

```bash
bundle install
bin/rails generate moderntw_confirms:install
```

The generator:

1. Copies the modal to `app/views/shared/_moderntw_confirms_modal.html.erb`.
2. Adds `<%= render 'shared/moderntw_confirms_modal' %>` before `</body>` in `app/views/layouts/application.html.erb`.
3. Loads the script, depending on what the app uses:
   - importmap: a pin in `config/importmap.rb` and an import in `app/javascript/application.js`
   - esbuild, Bun, Rollup or Webpacker: a copy of the script in `app/javascript/moderntw_confirms.js` and an import in the entry file. Bundlers cannot read files inside a gem, so run the generator again after upgrading to refresh the copy.
   - Sprockets: `//= require moderntw_confirms` in `app/assets/javascripts/application.js`
4. Creates `config/initializers/moderntw_confirms.rb`.

If it cannot find a JavaScript entry point or the layout, it says so and tells you what to add by hand. If you have more than one layout, add the render line to the others. A page without the modal falls back to the browser's dialog.

Running the generator again is safe. It asks before overwriting a partial you have changed.

## Usage

With Turbo:

```erb
<%= link_to "Delete", item_path(@item),
      data: { turbo_method: :delete, turbo_confirm: "Delete this item?" } %>

<%= button_to "Remove", item_path(@item), method: :delete,
      data: { turbo_confirm: "Remove it?" } %>

<%= form_with model: @item, data: { turbo_confirm: "Save changes?" } do |f| %>
  <%= f.text_field :name %>
  <%= f.submit "Save" %>
<% end %>
```

With rails-ujs:

```erb
<%= link_to "Delete", item_path(@item), method: :delete,
      data: { confirm: "Delete this item?" } %>
```

The confirm can sit on a link, a button, a submit input or the form itself. A form asks when it is submitted, including by Enter in a field and by `requestSubmit()` from your own code.

## Options on the element

These go next to the confirm message. All are optional.

| Attribute | What it does |
| --- | --- |
| `data-moderntw-variant` | `danger` or `default`. Overrides the guess made from the message. |
| `data-moderntw-title` | Title for this confirm. |
| `data-moderntw-confirm-text` | Label of the confirm button. |
| `data-moderntw-cancel-text` | Label of the cancel button. |

```erb
<%= button_to "Send", send_invoice_path(@invoice),
      data: { turbo_confirm: "The invoice goes to the customer today.",
              moderntw_title: "Send invoice",
              moderntw_confirm_text: "Send",
              moderntw_cancel_text: "Not yet" } %>
```

On a form, the options are read from the submit button first and then from the form.

## Danger styling

A dangerous confirm gets the red button, the warning icon and its own title, and opens with Cancel focused so that Enter does not carry it out.

A confirm is dangerous when `data-moderntw-variant="danger"` says so. Without that attribute the script looks for one of these English words in the message, as whole words in any of their usual forms:

    delete  remove  destroy  reset  clear  drop  erase  cancel

"Deleted" and "removing" match. "Dropdown" and "preset" do not. For messages in other languages, set the variant yourself.

## Themes and colours

Each time the modal opens it looks at the page.

**Light or dark.** It reads the page's background colour: the deepest full-screen wrapper that has one, then `<body>`, then `<html>`. A dark background gets a dark modal, and the panel is the page's own colour made a little lighter, so it matches a slate page as well as a zinc one.

**Confirm button.** If the element that was clicked is a filled button that stands out from the page, the confirm button takes its colour. If not, it uses `--color-primary` or `--primary` from your CSS when one of them is a colour, and blue otherwise. The button text is white or dark, whichever reads on that colour.

**Danger.** A dangerous confirm stays red. It copies the trigger only when the trigger is itself red, then tries `--color-danger`, `--color-error`, `--color-destructive` and `--destructive`, then falls back to its own red.

To fix any of this instead of having it worked out:

```ruby
# config/initializers/moderntw_confirms.rb
ModerntwConfirms.configure do |config|
  config.theme = :dark              # :auto (default), :light or :dark
  config.accent_color = "#4f46e5"   # any CSS colour
  config.danger_color = "#b91c1c"
end
```

Or set CSS variables anywhere in your stylesheet. A variable you set wins over what the script works out.

```css
:root {
  --moderntw-accent: oklch(0.51 0.23 277);
  --moderntw-radius: 0.5rem;
}
```

| Variable | Sets | Default (light / dark) |
| --- | --- | --- |
| `--moderntw-accent` | confirm button, icon, focus outline | matched to the page, else `#2563eb` / `#3b82f6` |
| `--moderntw-danger` | the same, for dangerous confirms | `#dc2626` / `#ef4444` |
| `--moderntw-surface` | panel background | `#ffffff` / tint of the page |
| `--moderntw-text` | title and cancel label | `#111827` / `#f9fafb` |
| `--moderntw-muted` | message | `#4b5563` / `#d1d5db` |
| `--moderntw-border` | cancel button border | `#d1d5db` / tint of the page |
| `--moderntw-hover` | cancel button on hover | `#f3f4f6` / tint of the page |
| `--moderntw-backdrop` | layer behind the panel | `rgba(17, 24, 39, 0.4)` / `rgba(0, 0, 0, 0.6)` |
| `--moderntw-radius` | panel corners | `1rem` |
| `--moderntw-button-radius` | button corners | `0.75rem` |

## From JavaScript

```js
const ok = await ModerntwConfirms.confirm("Archive 12 invoices?", {
  title: "Archive",
  confirmText: "Archive",
  cancelText: "Keep",
  variant: "default",    // or "danger"
  trigger: event.target  // optional: the button whose colour to copy
})

if (ok) { /* ... */ }
```

It returns a promise that resolves to `true` or `false`. If the modal is not on the page it uses `window.confirm`.

## Translations

The partial takes its fixed texts from I18n and falls back to English:

```yaml
ro:
  moderntw_confirms:
    title: "Confirmare"
    danger_title: "Ești sigur?"
    confirm: "Confirmă"
    cancel: "Renunță"
```

## Keyboard and mouse

- Focus starts on Confirm, or on Cancel when the confirm is dangerous. Enter presses the focused button.
- Escape cancels. So does a click outside the panel.
- Tab and Shift+Tab stay inside the modal.
- Focus goes back to the element that had it before the modal opened.
- The open and close animation is skipped for people who ask their system for reduced motion.

## Phones

On phones the gem leaves the browser's native dialog alone by default. A device counts as a phone when it has a touch screen and either a viewport of 768px or less or a mobile user agent.

```ruby
config.enable_on_mobile = true   # use the modal there too
```

## Configuration

| Option | Default | |
| --- | --- | --- |
| `theme` | `:auto` | `:auto`, `:light` or `:dark` |
| `accent_color` | `nil` | CSS colour for the confirm button. `nil` matches the page. |
| `danger_color` | `nil` | CSS colour for dangerous confirms. |
| `enable_on_mobile` | `false` | Show the modal on phones. |

Both `config.theme = :dark` and `config[:theme] = :dark` work. Restart the server after changing the initializer.

`backdrop_class`, `modal_class`, `confirm_button_class` and `cancel_button_class` from older versions are still accepted, but they never had an effect and setting one prints a warning. Tailwind only generates classes it finds in your app's files, so classes belong in the partial.

## Changing the modal

The partial is yours once it is copied. Restyle it with any Tailwind classes. The script finds its elements through these attributes, so keep them:

| Attribute | Element | Required |
| --- | --- | --- |
| `id="moderntw-confirm-modal"` | outer wrapper | yes |
| `data-modal-message` | where the confirm text goes | yes |
| `data-modal-confirm` | confirm button | yes |
| `data-modal-cancel` | cancel button | yes |
| `data-modal-panel` | the box. A click outside it cancels. | no |
| `data-modal-title` | title. `data-title-default` and `data-title-danger` hold its two texts. | no |
| `data-modal-icon="info"`, `data-modal-icon="danger"` | the two icons | no |
| `data-modal-label` | inside a button, the part to replace when a label is set. Use it if a button also holds an icon. | no |
| `data-theme` | on the wrapper. Turns on theming and colour matching. | no |

Colours in the partial are classes such as `bg-[color:var(--mtc-tone)]`. `--mtc-tone` is the accent or the danger colour, depending on the confirm. To use a fixed Tailwind colour somewhere, replace the class, for example with `bg-indigo-600`.

The animation is plain CSS in the `<style>` block at the bottom of the partial. The script adds `modal-showing` to the wrapper to open it and removes it to close, then hides the wrapper 300ms later. Keep transitions at 300ms or shorter.

### Content Security Policy

The `<style>` block carries the request's CSP nonce when there is one. For it to be accepted, `style-src` has to be among `content_security_policy_nonce_directives`.

## When the modal cannot be used

The script falls back to `window.confirm` if the modal is not in the page after three attempts 500ms apart, if a required element is missing, or if showing the modal throws.

## Upgrading from 1.1

The script works with a partial copied by 1.1 and leaves its look alone. Themes, colour matching and translations need the new partial: run the generator again and accept the overwrite, or copy your changes across.

Two things to clean up by hand if you installed with 1.1.1:

- Remove these lines if the generator added them. They point at a file that was never shipped and stop all JavaScript on the page.

  ```js
  // app/javascript/controllers/index.js
  import ConfirmModalController from "moderntw_confirms/confirm_modal_controller"
  application.register("moderntw-confirms", ConfirmModalController)
  ```

  ```ruby
  # config/importmap.rb
  pin "moderntw_confirms/confirm_modal_controller", to: "moderntw_confirms/confirm_modal_controller.js"
  ```

- Delete the four `*_class` lines from `config/initializers/moderntw_confirms.rb`.

## Development

```bash
bundle install
bundle exec rake
```

That runs the specs and RuboCop. The browser specs in `spec/system` drive a small Rails app in headless Chrome, so Chrome or Chromium has to be installed.

## Contributing

Bug reports and pull requests are welcome at https://github.com/rcbt17/moderntw_confirms.

## License

MIT. See [LICENSE.txt](LICENSE.txt).
