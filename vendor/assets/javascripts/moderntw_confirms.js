(function() {
  'use strict';

  const CONFIRMED_ATTR = 'data-moderntw-confirmed';
  const VARIANT_ATTR = 'data-moderntw-variant';
  const CONFIRM_ATTRS = ['data-turbo-confirm', 'data-confirm'];

  // Whole words only, so "dropdown", "preset" and "clearly" do not count.
  const DANGER_WORDS = new RegExp(
    '\\b(' + [
      'delet(e|es|ed|ing|ion)',
      'remov(e|es|ed|ing|al)',
      'destroy(s|ed|ing)?',
      'reset(s|ting)?',
      'clear(s|ed|ing)?',
      'drop(s|ped|ping)?',
      'eras(e|es|ed|ing)',
      'cancel(s|ed|led|ing|ling|lation)?'
    ].join('|') + ')\\b',
    'i'
  );

  const confirmMessage = (element) => {
    if (!element || !element.getAttribute) return null;
    return element.getAttribute('data-turbo-confirm') || element.getAttribute('data-confirm');
  };

  const isConfirmed = (element) => {
    return !!(element && element.hasAttribute && element.hasAttribute(CONFIRMED_ATTR));
  };

  // First value of `name` found on the elements, in order.
  const attributeFrom = (elements, name) => {
    for (const element of elements) {
      if (element && element.getAttribute) {
        const value = element.getAttribute(name);
        if (value !== null && value !== '') return value;
      }
    }
    return null;
  };

  // ---- Colour helpers, used to match the modal to the page ----------------

  let colorContext = null;

  // Any colour the browser understands (hex, rgb, oklch, ...) as
  // { r, g, b, a }. The browser does the conversion by painting one pixel.
  const parseColor = (value) => {
    const text = String(value || '').trim();
    if (!text) return null;

    try {
      if (window.CSS && CSS.supports && !CSS.supports('color', text)) return null;

      if (!colorContext) {
        const canvas = document.createElement('canvas');
        canvas.width = 1;
        canvas.height = 1;
        colorContext = canvas.getContext('2d', { willReadFrequently: true });
      }
      if (!colorContext) return null;

      colorContext.clearRect(0, 0, 1, 1);
      colorContext.fillStyle = text;
      colorContext.fillRect(0, 0, 1, 1);

      const data = colorContext.getImageData(0, 0, 1, 1).data;
      return { r: data[0], g: data[1], b: data[2], a: data[3] / 255 };
    } catch (error) {
      return null;
    }
  };

  const toRgb = (color) => `rgb(${color.r}, ${color.g}, ${color.b})`;

  // WCAG relative luminance, 0 (black) to 1 (white).
  const luminance = (color) => {
    const channel = (value) => {
      const c = value / 255;
      return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b);
  };

  const contrast = (a, b) => {
    const la = luminance(a);
    const lb = luminance(b);
    return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
  };

  const isRed = (color) => {
    const r = color.r / 255;
    const g = color.g / 255;
    const b = color.b / 255;
    const max = Math.max(r, g, b);
    const min = Math.min(r, g, b);
    const delta = max - min;
    if (delta === 0 || max !== r) return false;

    const lightness = (max + min) / 2;
    const saturation = delta / (1 - Math.abs(2 * lightness - 1));
    const hue = (60 * (((g - b) / delta) % 6) + 360) % 360;

    return (hue <= 20 || hue >= 340) && saturation >= 0.45 && lightness >= 0.2 && lightness <= 0.75;
  };

  const opaqueBackground = (element) => {
    const color = parseColor(getComputedStyle(element).backgroundColor);
    return color && color.a >= 0.9 ? color : null;
  };

  // The colour behind the page content: the deepest full-screen wrapper that
  // has a background, then <body>, then <html>.
  const pageBackground = () => {
    const covers = (element) => {
      const rect = element.getBoundingClientRect();
      return rect.width >= window.innerWidth * 0.9 && rect.height >= window.innerHeight * 0.9;
    };

    const candidates = [document.documentElement, document.body];
    let node = document.body;

    for (let depth = 0; node && depth < 4; depth++) {
      node = Array.from(node.children).find((child) => {
        return child.id !== 'moderntw-confirm-modal' && covers(child);
      });
      if (node) candidates.push(node);
    }

    for (const element of candidates.reverse()) {
      const color = element && opaqueBackground(element);
      if (color) return color;
    }

    // Nothing paints a background, so the browser's own canvas shows.
    const scheme = getComputedStyle(document.documentElement).colorScheme || '';
    const prefersDark = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
    const darkCanvas = /dark/.test(scheme) && (!/light/.test(scheme) || prefersDark);

    return darkCanvas ? { r: 18, g: 18, b: 18, a: 1 } : { r: 255, g: 255, b: 255, a: 1 };
  };

  class ModerntwConfirms {
    constructor() {
      this.modal = null;
      this.currentCallback = null;
      this.focusedElementBeforeModal = null;
      this.initialized = false;
      this.initializationAttempts = 0;
      this.maxInitAttempts = 3;
      this.useModal = true;
      this.enableOnMobile = false;

      try {
        this.init();
      } catch (error) {
        console.error('ModerntwConfirms: Initialization failed', error);
        this.fallbackToNative();
      }
    }

    init() {
      if (this.initialized || this.initializationAttempts >= this.maxInitAttempts) {
        return;
      }

      this.initializationAttempts++;

      if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', () => this.setup());
      } else {
        this.setup();
      }
    }

    setup() {
      try {
        this.modal = document.getElementById('moderntw-confirm-modal');

        if (!this.modal) {
          if (this.initializationAttempts < this.maxInitAttempts) {
            setTimeout(() => this.init(), 500);
            return;
          } else {
            console.warn('ModerntwConfirms: Modal not found after multiple attempts. Falling back to native confirms.');
            this.fallbackToNative();
            return;
          }
        }

        this.setupModalElements();
        this.readConfiguration();
        this.useModal = this.shouldUseModal();

        this.interceptTurboConfirms();
        this.setupModalHandlers();
        this.initialized = true;

      } catch (error) {
        console.error('ModerntwConfirms: Setup failed', error);
        this.fallbackToNative();
      }
    }

    fallbackToNative() {
      this.useModal = false;

      this.setTurboConfirmMethod((message) => {
        return Promise.resolve(window.confirm(message));
      });
    }

    // Turbo 8 reads Turbo.config.forms.confirm. Turbo 7 only has setConfirmMethod.
    setTurboConfirmMethod(method) {
      const turbo = window.Turbo;
      if (!turbo) return;

      if (turbo.config && turbo.config.forms) {
        turbo.config.forms.confirm = method;
      } else if (typeof turbo.setConfirmMethod === 'function') {
        turbo.setConfirmMethod(method);
      }
    }

    // Runs `action` with the confirm attributes taken off `elements`, so that
    // Turbo and rails-ujs do not ask a second time. The attributes come back
    // shortly after.
    withoutConfirm(elements, action) {
      const saved = elements.filter(Boolean).map((element) => {
        const values = CONFIRM_ATTRS.map((name) => element.getAttribute(name));
        CONFIRM_ATTRS.forEach((name) => element.removeAttribute(name));
        element.setAttribute(CONFIRMED_ATTR, 'true');
        return { element, values };
      });

      try {
        action();
      } finally {
        setTimeout(() => {
          saved.forEach(({ element, values }) => {
            CONFIRM_ATTRS.forEach((name, index) => {
              if (values[index] !== null) element.setAttribute(name, values[index]);
            });
            element.removeAttribute(CONFIRMED_ATTR);
          });
        }, 100);
      }
    }

    setupModalElements() {
      this.backdrop = this.modal.querySelector('[data-modal-backdrop]');
      this.panel = this.modal.querySelector('[data-modal-panel]');
      this.messageEl = this.modal.querySelector('[data-modal-message]');
      this.titleEl = this.modal.querySelector('[data-modal-title]');
      this.confirmBtn = this.modal.querySelector('[data-modal-confirm]');
      this.cancelBtn = this.modal.querySelector('[data-modal-cancel]');
      this.iconWrapper = this.modal.querySelector('[data-modal-icon-wrapper]');
      this.infoIcon = this.modal.querySelector('[data-modal-icon="info"]');
      this.dangerIcon = this.modal.querySelector('[data-modal-icon="danger"]');

      if (!this.messageEl || !this.confirmBtn || !this.cancelBtn) {
        throw new Error('Critical modal elements not found');
      }

      // Partials copied before 1.2 have no data-theme and carry their colours
      // as Tailwind classes. They keep working as they did.
      this.themed = this.modal.hasAttribute('data-theme');

      // The modal outlives page visits (data-turbo-permanent), so the labels
      // written in the partial are kept on the buttons themselves.
      [this.confirmBtn, this.cancelBtn].forEach((button) => {
        const label = this.labelOf(button);
        if (!label.hasAttribute('data-default-text')) {
          label.setAttribute('data-default-text', label.textContent.trim());
        }
      });
    }

    interceptTurboConfirms() {
      // Anything Turbo submits itself ends up here. Submissions this script
      // has already confirmed are let through.
      this.setTurboConfirmMethod((message, element, submitter) => {
        return new Promise((resolve) => {
          if (isConfirmed(element) || isConfirmed(submitter)) {
            resolve(true);
            return;
          }

          try {
            this.showModal(message, resolve, [submitter, element]);
          } catch (error) {
            console.error('ModerntwConfirms: Error showing modal', error);
            resolve(window.confirm(message));
          }
        });
      });

      // Forms that carry the confirm on the <form> tag, and forms submitted
      // from code with requestSubmit(). Links, buttons and submit inputs are
      // handled on click below.
      this.submitHandler = (event) => {
        try {
          const form = event.target;
          const submitter = event.submitter || null;

          if (!form || form.tagName !== 'FORM') return;
          if (isConfirmed(form) || isConfirmed(submitter)) return;

          const source = confirmMessage(submitter) ? submitter : form;
          const message = confirmMessage(source);
          if (!message) return;

          event.preventDefault();
          event.stopImmediatePropagation();

          this.showModal(message, (confirmed) => {
            if (!confirmed) return;

            this.withoutConfirm([form, submitter], () => {
              if (submitter) {
                form.requestSubmit(submitter);
              } else {
                form.requestSubmit();
              }
            });
          }, [submitter, form]);
        } catch (error) {
          console.error('ModerntwConfirms: Error in submit handler', error);
        }
      };

      document.addEventListener('submit', this.submitHandler, true);

      this.clickHandler = (event) => {
        try {
          let element = event.target;

          while (element && element !== document.body) {
            if (element.hasAttribute('data-turbo-confirm') || element.hasAttribute('data-confirm')) {
              break;
            }
            element = element.parentElement;
          }

          if (!element || element === document.body) return;

          // A click somewhere inside a form is not a submission. The submit
          // handler deals with the form when it is actually submitted.
          if (element.tagName === 'FORM') return;

          const message = confirmMessage(element);

          if (message && !isConfirmed(element)) {
            event.preventDefault();
            event.stopPropagation();
            event.stopImmediatePropagation();

            this.showModal(message, (confirmed) => {
              if (!confirmed) return;

              const submitsForm = element.form &&
                (element.tagName === 'BUTTON' || element.tagName === 'INPUT') &&
                (element.type === 'submit' || element.type === 'image');

              this.withoutConfirm([element], () => {
                if (submitsForm) {
                  element.form.requestSubmit(element);
                } else {
                  element.click();
                }
              });
            }, [element]);

            return false;
          }
        } catch (error) {
          console.error('ModerntwConfirms: Error in click handler', error);
        }
      };

      document.addEventListener('click', this.clickHandler, true);
    }

    setupModalHandlers() {
      if (this.cancelBtn) {
        this.cancelBtnHandler = () => this.handleAction(false);
        this.cancelBtn.addEventListener('click', this.cancelBtnHandler);
      }

      // A click anywhere outside the panel cancels. Listening on the backdrop
      // element alone is not enough: the layer that centres the panel sits on
      // top of it and takes the click.
      this.outsideClickHandler = (event) => {
        if (this.panel && !this.panel.contains(event.target)) {
          this.handleAction(false);
        }
      };
      this.modal.addEventListener('click', this.outsideClickHandler);

      if (this.confirmBtn) {
        this.confirmBtnHandler = () => this.handleAction(true);
        this.confirmBtn.addEventListener('click', this.confirmBtnHandler);
      }

      this.escHandler = (e) => {
        if (e.key === 'Escape' && this.isModalOpen()) {
          e.preventDefault();
          this.handleAction(false);
        }
      };
      document.addEventListener('keydown', this.escHandler);

      this.tabHandler = (e) => {
        if (e.key === 'Tab' && this.isModalOpen()) {
          this.trapFocus(e);
        }
      };
      this.modal.addEventListener('keydown', this.tabHandler);
    }

    // `source` is the element that asked, or a list of them (a submit button
    // and its form). `options` are for calls from code and win over
    // attributes: { title, confirmText, cancelText, variant }.
    showModal(message, callback, source, options) {
      if (!this.modal || !this.initialized || !this.useModal) {
        const result = window.confirm(message);
        if (callback) callback(result);
        return;
      }

      try {
        // A second confirm can be asked for while the first is still closing,
        // or still open. Settle the first one before starting.
        if (this.closing) this.finishClose();
        if (this.currentCallback) {
          const unanswered = this.currentCallback;
          this.currentCallback = null;
          unanswered(false);
        }

        const sources = [].concat(source || []).filter(Boolean);
        const settings = options || {};
        const setting = (key, attribute) => {
          return settings[key] != null ? String(settings[key]) : attributeFrom(sources, attribute);
        };

        this.currentCallback = callback;
        this.focusedElementBeforeModal = document.activeElement;

        if (this.messageEl) {
          this.messageEl.textContent = String(message || 'Are you sure?');
        }

        const type = this.resolveType(message, setting('variant', VARIANT_ATTR));
        this.setModalType(type);

        const title = setting('title', 'data-moderntw-title');
        if (title && this.titleEl) this.titleEl.textContent = title;

        this.setLabel(this.confirmBtn, setting('confirmText', 'data-moderntw-confirm-text'));
        this.setLabel(this.cancelBtn, setting('cancelText', 'data-moderntw-cancel-text'));

        if (this.themed) {
          const trigger = sources.find((element) => element.tagName && element.tagName !== 'FORM');
          this.applyTheme(trigger, type);
        }

        this.modal.classList.remove('hidden');
        this.modal.offsetHeight;

        requestAnimationFrame(() => {
          this.modal.classList.add('modal-showing');
        });

        // Enter should not carry out a destructive action by accident, so
        // those open with Cancel focused.
        const focusTarget = type === 'danger' ? this.cancelBtn : this.confirmBtn;
        setTimeout(() => {
          if (focusTarget) {
            focusTarget.focus();
          }
        }, 100);

        if (this.previousOverflow === undefined) {
          this.previousOverflow = document.body.style.overflow;
        }
        document.body.style.overflow = 'hidden';

      } catch (error) {
        console.error('ModerntwConfirms: Error showing modal', error);
        const result = window.confirm(message);
        if (callback) callback(result);
      }
    }

    // An explicit variant wins. Without one the message is checked for
    // English words such as "delete".
    resolveType(message, variant) {
      if (variant === 'danger') return 'danger';
      if (variant === 'default') return 'info';

      return DANGER_WORDS.test(String(message || '')) ? 'danger' : 'info';
    }

    setModalType(type) {
      try {
        const danger = type === 'danger';

        this.modal.setAttribute('data-variant', danger ? 'danger' : 'default');

        if (this.infoIcon) this.infoIcon.classList.toggle('hidden', danger);
        if (this.dangerIcon) this.dangerIcon.classList.toggle('hidden', !danger);

        // Partials from before 1.2 switch whole class lists. Newer ones take
        // their colours from data-variant and need none of this.
        if (this.iconWrapper) {
          const iconClass = this.iconWrapper.getAttribute(
            danger ? 'data-icon-danger-class' : 'data-icon-default-class'
          );

          if (iconClass) {
            this.iconWrapper.className = iconClass;
          } else if (!this.themed) {
            this.iconWrapper.className = danger
              ? 'flex h-12 w-12 items-center justify-center rounded-full bg-red-50'
              : 'flex h-12 w-12 items-center justify-center rounded-full bg-blue-50';
          }
        }

        if (this.confirmBtn) {
          const buttonClass = this.confirmBtn.getAttribute(
            danger ? 'data-confirm-danger-class' : 'data-confirm-default-class'
          );
          if (buttonClass) this.confirmBtn.className = buttonClass;
        }

        if (this.titleEl) {
          this.titleEl.textContent = danger
            ? (this.titleEl.getAttribute('data-title-danger') || 'Are you absolutely sure?')
            : (this.titleEl.getAttribute('data-title-default') || 'Confirmation Required');
        }
      } catch (error) {
        console.error('ModerntwConfirms: Error setting modal type', error);
      }
    }

    // A button's text lives in [data-modal-label] when the partial has one,
    // so that an icon next to it survives. Otherwise it is the button itself.
    labelOf(button) {
      return button.querySelector('[data-modal-label]') || button;
    }

    setLabel(button, text) {
      if (!button) return;

      const label = this.labelOf(button);
      label.textContent = text || label.getAttribute('data-default-text') || label.textContent;
    }

    // Light or dark, and the colour of the confirm button, worked out from
    // the page each time the modal opens.
    applyTheme(trigger, type) {
      try {
        const style = this.modal.style;
        const page = pageBackground();
        const pageIsDark = luminance(page) < 0.4;
        const wanted = this.modal.getAttribute('data-theme');
        const dark = wanted === 'dark' || (wanted !== 'light' && pageIsDark);

        this.modal.setAttribute('data-theme-applied', dark ? 'dark' : 'light');

        // A dark panel is tinted with the page's own colour.
        if (dark && pageIsDark) {
          style.setProperty('--mtc-auto-page', toRgb(page));
        } else {
          style.removeProperty('--mtc-auto-page');
        }

        ['--mtc-auto-accent', '--mtc-auto-danger', '--mtc-auto-on-tone'].forEach((name) => {
          style.removeProperty(name);
        });

        const matched = this.colorFromTrigger(trigger, page, type) || this.colorFromApp(type);
        if (matched) {
          style.setProperty(type === 'danger' ? '--mtc-auto-danger' : '--mtc-auto-accent', matched);
        }

        // White or dark text, whichever reads on the button colour.
        const tone = parseColor(getComputedStyle(this.modal).getPropertyValue('--mtc-tone'));
        if (tone) {
          style.setProperty('--mtc-auto-on-tone', luminance(tone) > 0.45 ? '#111827' : '#ffffff');
        }
      } catch (error) {
        console.error('ModerntwConfirms: Error applying theme', error);
      }
    }

    // If the thing that was clicked is a filled button that stands out from
    // the page, the confirm button takes its colour. A danger modal only
    // copies a red.
    colorFromTrigger(trigger, page, type) {
      if (!trigger || !trigger.isConnected) return null;

      const color = opaqueBackground(trigger);
      if (!color) return null;

      // Dark on light or light on dark stands out by contrast, a yellow or
      // a sky blue by being colourful. A pale grey does neither.
      const colourful = (Math.max(color.r, color.g, color.b) - Math.min(color.r, color.g, color.b)) / 255 >= 0.4;
      if (contrast(color, page) < 3 && !colourful) return null;
      if (type === 'danger' && !isRed(color)) return null;

      return toRgb(color);
    }

    // Otherwise the app's own colour, if it publishes one as a CSS variable.
    // Tailwind 4 themes, daisyUI and shadcn/ui use these names.
    colorFromApp(type) {
      const names = type === 'danger'
        ? ['--color-danger', '--color-error', '--color-destructive', '--destructive']
        : ['--color-primary', '--primary'];
      const root = getComputedStyle(document.documentElement);

      for (const name of names) {
        const value = root.getPropertyValue(name).trim();
        if (value && parseColor(value)) return value;
      }

      return null;
    }

    // Starts the close animation. The answer is delivered when it ends.
    handleAction(confirmed) {
      if (!this.modal || this.closing) return;

      this.closing = { confirmed };
      this.modal.classList.remove('modal-showing');
      this.closeTimer = setTimeout(() => this.finishClose(), 300);
    }

    finishClose() {
      if (!this.closing) return;

      const confirmed = this.closing.confirmed;
      this.closing = null;
      clearTimeout(this.closeTimer);

      try {
        this.modal.classList.add('hidden');

        document.body.style.overflow = this.previousOverflow || '';
        this.previousOverflow = undefined;

        if (this.focusedElementBeforeModal && this.focusedElementBeforeModal.focus) {
          try {
            this.focusedElementBeforeModal.focus();
          } catch (e) {
          }
        }
      } catch (error) {
        console.error('ModerntwConfirms: Error closing modal', error);
      }

      if (this.currentCallback) {
        const callback = this.currentCallback;
        this.currentCallback = null;
        callback(confirmed);
      }
    }

    isModalOpen() {
      return this.modal && !this.modal.classList.contains('hidden');
    }

    trapFocus(e) {
      try {
        const focusableElements = this.modal.querySelectorAll(
          'button, [href], input, select, textarea, [tabindex]:not([tabindex="-1"])'
        );

        if (focusableElements.length === 0) return;

        const firstFocusable = focusableElements[0];
        const lastFocusable = focusableElements[focusableElements.length - 1];

        if (e.shiftKey && document.activeElement === firstFocusable) {
          e.preventDefault();
          lastFocusable.focus();
        } else if (!e.shiftKey && document.activeElement === lastFocusable) {
          e.preventDefault();
          firstFocusable.focus();
        }
      } catch (error) {
        console.error('ModerntwConfirms: Error trapping focus', error);
      }
    }

    destroy() {
      if (this.submitHandler) {
        document.removeEventListener('submit', this.submitHandler, true);
      }
      if (this.clickHandler) {
        document.removeEventListener('click', this.clickHandler, true);
      }
      if (this.escHandler) {
        document.removeEventListener('keydown', this.escHandler);
      }
      if (this.cancelBtn && this.cancelBtnHandler) {
        this.cancelBtn.removeEventListener('click', this.cancelBtnHandler);
      }
      if (this.modal && this.outsideClickHandler) {
        this.modal.removeEventListener('click', this.outsideClickHandler);
      }
      if (this.confirmBtn && this.confirmBtnHandler) {
        this.confirmBtn.removeEventListener('click', this.confirmBtnHandler);
      }
      if (this.modal && this.tabHandler) {
        this.modal.removeEventListener('keydown', this.tabHandler);
      }
    }

    readConfiguration() {
      try {
        if (!this.modal || !this.modal.dataset) {
          this.enableOnMobile = false;
          return;
        }

        this.enableOnMobile = this.modal.dataset.enableOnMobile === 'true';
      } catch (error) {
        console.error('ModerntwConfirms: Error reading configuration', error);
        this.enableOnMobile = false;
      }
    }

    shouldUseModal() {
      try {
        if (this.enableOnMobile) {
          return true;
        }

        return !this.isMobileDevice();
      } catch (error) {
        console.error('ModerntwConfirms: Error determining modal usage preference', error);
        return true;
      }
    }

    isMobileDevice() {
      try {
        const touchCapable = ('ontouchstart' in window) || (navigator.maxTouchPoints > 0) || (navigator.msMaxTouchPoints > 0);
        const narrowViewport = window.matchMedia ? window.matchMedia('(max-width: 768px)').matches : false;
        const userAgent = navigator.userAgent || navigator.vendor || window.opera || '';
        const mobileRegex = /Mobi|Android|iP(ad|hone|od)|Silk|Kindle|BlackBerry|IEMobile|Opera Mini/i;

        return touchCapable && (narrowViewport || mobileRegex.test(userAgent));
      } catch (error) {
        console.error('ModerntwConfirms: Error detecting device type', error);
        return false;
      }
    }
  }

  // ModerntwConfirms.confirm("Archive it?", { title: "Archive" }).then((ok) => ...)
  // Options: title, confirmText, cancelText, variant ("danger" or "default"),
  // trigger (an element whose colour the confirm button may copy).
  ModerntwConfirms.confirm = function(message, options) {
    return new Promise((resolve) => {
      const instance = window.moderntwConfirmsInstance;

      if (instance) {
        instance.showModal(message, resolve, options && options.trigger, options);
      } else {
        resolve(window.confirm(message));
      }
    });
  };

  if (typeof window !== 'undefined') {
    window.ModerntwConfirms = ModerntwConfirms;

    const initializeOnce = () => {
      try {
        if (window.moderntwConfirmsInstance && window.moderntwConfirmsInstance.destroy) {
          window.moderntwConfirmsInstance.destroy();
        }

        window.moderntwConfirmsInstance = new ModerntwConfirms();
      } catch (error) {
        console.error('ModerntwConfirms: Failed to initialize', error);
      }
    };

    if (window.Turbo) {
      initializeOnce();
    }

    document.addEventListener('turbo:load', initializeOnce);
    document.addEventListener('DOMContentLoaded', initializeOnce);

    if (document.readyState !== 'loading') {
      setTimeout(initializeOnce, 100);
    }
  }
})();
