ModerntwConfirms.configure do |config|
  # :auto makes the modal light on a light page and dark on a dark one.
  # :light and :dark pin it to one look.
  # config.theme = :auto

  # The confirm button takes its colour from the page: from the button that
  # was clicked if it is a filled one, otherwise from your app's
  # --color-primary. Set a CSS colour here to fix it instead.
  # config.accent_color = "#4f46e5"
  # config.danger_color = "#dc2626"

  # Phones get the browser's own confirm dialog by default.
  # Set this to true to show the modal there as well.
  # config.enable_on_mobile = true
end

# Everything else about the modal's look is in
# app/views/shared/_moderntw_confirms_modal.html.erb
