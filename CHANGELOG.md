# Changelog

## [1.2.0] - Unreleased

### Added
- Themes. The modal is light on a light page and dark on a dark one. `config.theme` takes `:auto` (the default), `:light` or `:dark`.
- Colour matching. The confirm button takes the colour of the filled button that was clicked, or the app's `--color-primary`. `config.accent_color` and `config.danger_color` fix the colours instead.
- CSS variables (`--moderntw-accent`, `--moderntw-surface`, `--moderntw-radius` and others) to restyle the modal from a stylesheet.
- `data-moderntw-variant`, `data-moderntw-title`, `data-moderntw-confirm-text` and `data-moderntw-cancel-text` on the element that asks.
- `ModerntwConfirms.confirm(message, options)` for use from JavaScript. It returns a promise.
- The partial's texts go through I18n (`moderntw_confirms.title`, `danger_title`, `confirm`, `cancel`).
- The generator handles apps bundled with esbuild, Bun or Rollup by copying the script into `app/javascript`.
- CSP nonce on the partial's `<style>` block, and no animation under `prefers-reduced-motion`.
- Browser tests.

### Fixed
- The generator no longer imports `moderntw_confirms/confirm_modal_controller`, a file that was never shipped. In importmap apps with Stimulus this stopped all JavaScript on the page.
- `config[:key]` and `config[:key] = value` work again.
- A confirm on a `<form>` tag no longer opens when a field inside the form is clicked. It opens when the form is submitted.
- `requestSubmit()` on a form with a confirm asks once. It used to ask again after every answer.
- The red circle behind the warning icon is drawn. Its class was only named in the script, where Tailwind does not look.
- A click outside the panel cancels. The backdrop never received the click.
- "Dropdown", "preset" and "clearly" no longer count as dangerous words.
- Titles set in the partial are no longer overwritten with fixed English text.
- A second confirm asked for while the first is closing no longer closes itself.
- The app boots without an asset pipeline.
- The generator finishes with instructions when it finds no JavaScript entry point or layout. It used to stop with an error.
- `document.body`'s `overflow` is put back to what it was.

### Changed
- A dangerous confirm opens with Cancel focused, so Enter does not carry it out.
- The modal is announced as `alertdialog` and described by its message.
- The gem depends on `railties` and no longer on all of `rails`.
- The script no longer logs to the console on phones.

### Deprecated
- `backdrop_class`, `modal_class`, `confirm_button_class` and `cancel_button_class`. They were never read. Setting one prints a warning, and they go away in 2.0.

### Upgrading
- Themes, colour matching and translations need the new partial. Run `bin/rails generate moderntw_confirms:install` again and accept the overwrite. A partial from 1.1 keeps working as it did.
- If you installed with 1.1.1, see "Upgrading from 1.1" in the README for two lines to remove.

## [1.1.1] - 2025-11-04

### Changed
- Configuration is now a plain object with accessor methods. Write `config.enable_on_mobile = true` where you used to write `config[:enable_on_mobile] = true`.
- `mattr_accessor` from ActiveSupport is no longer used.

### Known problems
- The hash form (`config[:key]`) raises `NoMethodError`. The original notes for this release said it still worked. It does not.

## [1.1.0] - 2025-10-24

### Added
- Phones get the browser's native confirm by default. Set `enable_on_mobile` to use the modal there too.

## [1.0.0] - 2025-10-21

First release.

### Added
- Modal replacement for `data-confirm` (rails-ujs) and `data-turbo-confirm` (Turbo)
- Works on elements added to the page later by Turbo or Ajax
- Fade and scale animation
- Escape cancels, Enter confirms, focus returns to where it was
- Install generator for importmap, Webpacker and the asset pipeline
- Initializer for configuration
