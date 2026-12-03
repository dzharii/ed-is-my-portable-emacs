;;; init-config.el --- tangled from init-config.org  -*- lexical-binding: t; -*-

(require 'package)
(require 'seq)

(defgroup ed nil
  "Portable ed configuration."
  :group 'convenience)

(defvar ed-cache-dir
  (file-name-as-directory
   (expand-file-name "emacs-ed"
                     (if (eq system-type 'windows-nt)
                         (or (getenv "LOCALAPPDATA") temporary-file-directory)
                       (or (getenv "XDG_CACHE_HOME")
                           (expand-file-name "~/.cache/")))))
  "Local, non-synced cache directory (mirrors early-init.el).")

;; Configure the package archives used by the committed configuration.
(setq package-archives
      '(("gnu"    . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa"  . "https://melpa.org/packages/")))

(setq package-archive-priorities
      '(("gnu" . 10)
        ("nongnu" . 8)
        ("melpa" . 5)))

;; Keep package metadata current without refreshing it on every startup.
(defcustom ed-package-archive-refresh-days 30
  "Days between package archive refreshes."
  :type 'integer
  :group 'ed)

(defconst ed-package-archive-refresh-stamp
  (expand-file-name "package-archives.refreshed" ed-cache-dir)
  "Timestamp for the last successful package archive refresh.")

(defconst ed-required-packages
  '(vertico
    orderless
    marginalia
    consult
    embark
    embark-consult
    corfu
    cape
    scala-mode
    powershell
    yaml-mode
    markdown-mode
    magit
    nyan-mode
    move-text)
  "External packages required by the committed ed configuration.")

;; Load cached package metadata without contacting the network.
(package-read-all-archive-contents)

(defun ed--package-archive-refresh-due-p ()
  "Return non-nil when package archive metadata should be refreshed."
  (or
   ;; Bootstrap when no usable local package metadata exists.
   (null package-archive-contents)

   ;; Refresh immediately when the configuration requires a missing package.
   (seq-some
    (lambda (package)
      (not (package-installed-p package)))
    ed-required-packages)

   ;; A missing stamp means no successful scheduled refresh is recorded.
   (not (file-exists-p ed-package-archive-refresh-stamp))

   ;; Refresh when the recorded package metadata age reaches the configured limit.
   (time-less-p
    (time-add
     (file-attribute-modification-time
      (file-attributes ed-package-archive-refresh-stamp))
     (days-to-time ed-package-archive-refresh-days))
    (current-time))))

;; Refresh monthly, or immediately when a required package is missing.
(when (ed--package-archive-refresh-due-p)
  (condition-case err
      (progn
        (package-refresh-contents)
        (make-directory ed-cache-dir t)
        (with-temp-file ed-package-archive-refresh-stamp)
        (message "ed: package archives refreshed."))
    (error
     (display-warning
      'ed
      (format "Package archive refresh failed: %s" (error-message-string err))
      :warning))))

(defvar ed--installed-packages-this-startup nil
  "Non-nil when ed installed at least one package during this startup.")

;; A use-package :init form runs before its package is required. On a truly
;; clean profile that can call an autoload before it exists, so first-run
;; bootstrap is explicit and finishes before any package-dependent form runs.
(defun ed--install-package-with-retry (package)
  "Install PACKAGE, retrying transient archive failures up to three times."
  (let ((attempt 0)
        last-error)
    (while (and (not (package-installed-p package)) (< attempt 3))
      (setq attempt (1+ attempt))
      (message "ed: installing first-run package %s (attempt %d/3)..."
               package attempt)
      (condition-case err
          (progn
            (package-install package)
            (setq ed--installed-packages-this-startup t))
        (error
         (setq last-error (error-message-string err))
         (message "ed: package %s attempt %d failed: %s"
                  package attempt last-error)
         (when (< attempt 3)
           (sleep-for (* attempt 2))))))
    (unless (package-installed-p package)
      (error
       "ed could not install required package %s after 3 attempts: %s. Check the network and restart ed"
       package last-error))))

(dolist (package ed-required-packages)
  (unless (package-installed-p package)
    (ed--install-package-with-retry package)))

;; Package byte compilation can create a *Warnings* window on the first run.
;; Keep that diagnostic buffer, but do not let it replace the requested file.
(defun ed--dismiss-installation-warnings ()
  "Keep first-run compiler warnings available without letting them steal the frame."
  (when ed--installed-packages-this-startup
    (dolist (name '("*Warnings*" "*Compile-Log*"))
      (when-let ((buffer (get-buffer name)))
        (delete-windows-on buffer)
        (bury-buffer buffer)))))
(add-hook 'emacs-startup-hook #'ed--dismiss-installation-warnings 100)

(require 'use-package)
(setq use-package-always-ensure t
      use-package-expand-minimally t)

(defcustom ed-rust-treesit-grammar-url
  (if (eq system-type 'windows-nt)
      "https://github.com/casouri/tree-sitter-module/releases/download/v2.5/libs-windows-x64.zip"
    "https://github.com/casouri/tree-sitter-module/releases/download/v2.5/libs-linux-x64.zip")
  "Precompiled grammar bundle containing the Rust tree-sitter parser."
  :type 'string
  :group 'ed)

(defcustom ed-rust-treesit-grammar-sha256
  (if (eq system-type 'windows-nt)
      "6534e33876db02053b3a2ebe730489a4a4b2472a9eebe213e183e81a61a34bab"
    "cfaf06f95bff797e65423e8a6a8c8b8482df927f96b387fe06f53bf0ba254fbd")
  "Expected SHA-256 checksum of `ed-rust-treesit-grammar-url'."
  :type 'string
  :group 'ed)

(setq modus-themes-italic-constructs t
      modus-themes-bold-constructs nil
      modus-themes-mixed-fonts t
      modus-themes-org-blocks 'gray-background
      ;; quiet, GitHub-ish syntax rather than a rainbow
      modus-themes-prompts '(bold)
      modus-themes-common-palette-overrides
      '((fringe unspecified)
        (comment fg-dim)
        (string green-cooler)))
(load-theme 'modus-operandi :no-confirm)

(let ((backups (expand-file-name "backups/" ed-cache-dir))
      (autos   (expand-file-name "auto-save/" ed-cache-dir)))
  (make-directory backups t)
  (make-directory autos t)
  (setq backup-directory-alist         `(("." . ,backups))
        auto-save-file-name-transforms `((".*" ,autos t))
        lock-file-name-transforms      `((".*" ,autos t))
        make-backup-files t
        backup-by-copying t
        delete-old-versions t
        version-control t
        kept-new-versions 6
        kept-old-versions 2))

;; Trim trailing whitespace only in code, never in prose formats.
(add-hook 'prog-mode-hook
          (lambda ()
            (add-hook 'before-save-hook #'delete-trailing-whitespace nil t)))

;; Remember point positions and minibuffer history outside the repository.
(setq save-place-file (expand-file-name "places" ed-cache-dir)
      savehist-file (expand-file-name "history" ed-cache-dir)
      recentf-save-file (expand-file-name "recentf" ed-cache-dir)
      bookmark-default-file (expand-file-name "bookmarks" ed-cache-dir)
      project-list-file (expand-file-name "projects" ed-cache-dir)
      tramp-persistency-file-name (expand-file-name "tramp" ed-cache-dir)
      url-configuration-directory (expand-file-name "url/" ed-cache-dir)
      org-id-locations-file (expand-file-name "org-id-locations" ed-cache-dir)
      recentf-max-saved-items 200)
(save-place-mode 1)
(savehist-mode 1)
(recentf-mode 1)

;; Reload files changed on disk; friendlier duplicate buffer names.
(setq global-auto-revert-non-file-buffers t
      auto-revert-remote-files nil)
(global-auto-revert-mode 1)
(require 'uniquify)
(setq uniquify-buffer-name-style 'forward)

;; Quality-of-life defaults.
(setq inhibit-startup-screen t
      initial-scratch-message nil
      use-short-answers t
      ring-bell-function 'ignore
      sentence-end-double-space nil
      create-lockfiles t)
(delete-selection-mode 1)         ; typing replaces the active region (modern)
(global-so-long-mode 1)           ; stay responsive in huge/minified files

(defvar ed--buffer-save-timer nil
  "Timer for saving modified files after a window or focus change.")

(defun ed--buffer-save-modified ()
  "Save all modified, writable file-visiting buffers without prompting."
  (setq ed--buffer-save-timer nil)
  (save-some-buffers
   t
   (lambda ()
     (and buffer-file-name
          (buffer-modified-p)
          (not buffer-read-only)))))

(defun ed--buffer-save-schedule (&optional _frame)
  "Schedule a save outside window and focus change callbacks."
  (unless (timerp ed--buffer-save-timer)
    (setq ed--buffer-save-timer
          (run-with-timer 0 nil #'ed--buffer-save-modified))))

(defun ed--buffer-save-on-focus-loss ()
  "Schedule a save when no Emacs frame has input focus."
  (unless (seq-some
           (lambda (frame)
             (eq (frame-focus-state frame) t))
           (frame-list))
    (ed--buffer-save-schedule)))

;; Switching between Emacs windows, including C-x o.
(add-hook 'window-selection-change-functions
          #'ed--buffer-save-schedule)

;; Switching from Emacs to another application.
(add-function :after after-focus-change-function
              #'ed--buffer-save-on-focus-loss)

;; Precise, modern trackpad/wheel scrolling; keep old keyboard scroll sane too.
(when (fboundp 'pixel-scroll-precision-mode)
  (pixel-scroll-precision-mode 1))
(setq scroll-conservatively 101
      scroll-margin 2
      scroll-preserve-screen-position t)

;; Select a readable monospaced font and explicit Windows Unicode fallbacks.
(defun ed-apply-fonts (&optional frame)
  "Apply the preferred text, symbol, and emoji fonts to FRAME."
  (with-selected-frame (or frame (selected-frame))
    (when (display-graphic-p)
      (catch 'done
        (dolist (family '("Cascadia Mono" "Cascadia Code" "JetBrains Mono"
                          "Consolas" "Fira Code" "DejaVu Sans Mono"
                          "Liberation Mono"))
          (when (find-font (font-spec :family family))
            (set-face-attribute 'default nil :family family :height 140)
            (throw 'done family))))
      (when (find-font (font-spec :family "Segoe UI Symbol"))
        (set-fontset-font t 'symbol (font-spec :family "Segoe UI Symbol") nil 'append))
      (let ((emoji (if (eq system-type 'windows-nt)
                       "Segoe UI Emoji" "Noto Color Emoji")))
        (when (find-font (font-spec :family emoji))
          (set-fontset-font t 'emoji (font-spec :family emoji) nil 'prepend))))))

(ed-apply-fonts)
(add-hook 'after-make-frame-functions #'ed-apply-fonts)

(when (and (boundp 'battery-status-function) battery-status-function)
  (setq battery-mode-line-format " [\U0001F50B %p%%]")
  (display-battery-mode 1))

;; Line numbers fixed width
(setq-default display-line-numbers-width 4)
;; Programming-buffer niceties.
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'text-mode-hook #'display-line-numbers-mode)
(add-hook 'prog-mode-hook #'electric-pair-local-mode)
(add-hook 'prog-mode-hook
          (lambda () (setq-local show-trailing-whitespace t)))
(setq-default indicate-empty-lines nil)  ; keep prose/terminals clean
(column-number-mode 1)
(show-paren-mode 1)
(setq show-paren-context-when-offscreen 'child-frame)

;; Discoverability: which-key is built in on Emacs 30.
(when (fboundp 'which-key-mode) (which-key-mode 1))

;; Handy built-ins that don't touch default bindings' meaning.
(winner-mode 1)      ; C-c <left>/<right> to undo/redo window layouts
(repeat-mode 1)      ; repeat map-able commands without the prefix
(when (fboundp 'editorconfig-mode) (editorconfig-mode 1))

(add-hook 'text-mode-hook #'visual-line-mode)

(defcustom ed-frame-max-width-px 1200
    "Maximum width of a normal graphical Emacs frame in pixels."
    :type 'integer
    :group 'ed)

  (defcustom ed-frame-horizontal-gap-px 12
    "Minimum gap between the frame and the monitor's horizontal edges."
    :type 'integer
    :group 'ed)

  (defcustom ed-frame-height-px 925
    "Native frame height in pixels passed to `set-frame-size'.
The title bar, menu bar, and window borders add a fixed amount on top of
this, so the on-screen window ends up taller than this number (currently
~1020px on screen for this value)."
    :type 'integer
    :group 'ed)

  (defun ed-place-frame (&optional frame)
    "Resize FRAME to a fixed height and pin it to the top of the work area."
    (let* ((frame (or frame (selected-frame)))
           (monitor-attributes (frame-monitor-attributes frame))
           (workarea (alist-get 'workarea monitor-attributes)))
      (when (and (display-graphic-p frame)
                 (listp workarea)
                 (= (length workarea) 4))
        (pcase-let ((`(,work-x ,work-y ,work-width ,work-height)
                     workarea))
          (let* ((available-width
                  (max 400
                       (- work-width
                          (* 2 ed-frame-horizontal-gap-px))))
                 (target-width
                  (min ed-frame-max-width-px available-width))
                 (target-height ed-frame-height-px)
                 (left
                  (+ work-x
                     (/ (- work-width target-width) 2)))
                 (top work-y))
            (set-frame-size
             frame target-width target-height t)
            (set-frame-position frame left top))))))

  (add-hook 'window-setup-hook #'ed-place-frame)
  (add-hook 'after-make-frame-functions #'ed-place-frame)

(require 'project)
(require 'seq)

(defun ed-modified-file-count ()
  "Return the number of modified file-visiting buffers."
  (seq-count
   (lambda (buffer)
     (with-current-buffer buffer
       (and buffer-file-name
            (buffer-modified-p))))
   (buffer-list)))

(defun ed-frame-title ()
  "Return a concise, privacy-safe title for the selected frame."
  (let* ((buffer-label
          (if buffer-file-name
              (file-name-nondirectory buffer-file-name)
            (buffer-name)))
         (project-label
          (when-let* ((current-project (project-current nil))
                      (root (project-root current-project)))
            (file-name-nondirectory
             (directory-file-name root))))
         (modified-count
          (ed-modified-file-count)))
    (concat
     "GNU Emacs"
     (when (> modified-count 0)
       (format " [%d unsaved]" modified-count))
     " - "
     buffer-label
     (when project-label
       (format " - %s" project-label)))))

(setq frame-title-format
      '(:eval (ed-frame-title)))

(use-package vertico
  :init (vertico-mode 1)
  :config (setq vertico-cycle t))

(use-package orderless
  :config
  (setq completion-styles '(orderless basic)
        completion-category-overrides '((file (styles basic partial-completion)))))

(use-package marginalia
  :init (marginalia-mode 1))

(use-package consult
  :bind (;; non-default keys only - defaults (C-s isearch, C-x b, M-g g) kept
         ("C-c b" . consult-buffer)
         ("C-c l" . consult-line)
         ("C-c i" . consult-imenu)
         ("C-c r" . consult-ripgrep)
         ("C-c f" . consult-find)
         ("C-c y" . consult-yank-pop))
  :config
  (setq consult-narrow-key "<"))

(use-package embark
  :bind (("C-." . embark-act)
         ("C-;" . embark-dwim)))

(use-package embark-consult
  :after (embark consult))

(use-package corfu
  :init (global-corfu-mode 1)
  :config
  (setq corfu-auto t
        corfu-auto-prefix 2
        corfu-auto-delay 0.15
        corfu-cycle t
        corfu-quit-no-match 'separator)
  
  ;; Shell completion backends may invoke external helper commands.
  ;; Do not run them automatically merely because text was typed.
  (add-hook 'eshell-mode-hook
            (lambda ()
              (setq-local corfu-auto nil)))
  
  (when (fboundp 'corfu-popupinfo-mode)
    (corfu-popupinfo-mode 1)))       ; docs beside the candidate

(use-package cape
  :init
  (add-to-list 'completion-at-point-functions #'cape-file)
  (add-to-list 'completion-at-point-functions #'cape-dabbrev))

(use-package nyan-mode
  :ensure t
  :commands nyan-create
  :init
  (setq nyan-animate-nyancat nil
        nyan-wavy-trail nil))

(use-package move-text
  :ensure t)
(move-text-default-bindings)

(defun indent-region-advice (&rest ignored)
  (let ((deactivate deactivate-mark))
    (if (region-active-p)
        (indent-region (region-beginning) (region-end))
      (indent-region (line-beginning-position) (line-end-position)))
    (setq deactivate-mark deactivate)))

(advice-add 'move-text-up :after 'indent-region-advice)
(advice-add 'move-text-down :after 'indent-region-advice)

(with-eval-after-load 'org
  (setq org-hide-emphasis-markers nil
        org-pretty-entities t
        org-startup-folded 'content
        org-return-follows-link t)

  ;; Edit Rust blocks with rust-ts-mode and tangle them as .rs files.
  (add-to-list 'org-src-lang-modes '("rust" . rust-ts))
  (add-to-list 'org-babel-tangle-lang-exts '("rust" . "rs")))

(global-set-key (kbd "C-x C-b") #'ibuffer)
(global-set-key (kbd "C-x k")   #'kill-current-buffer)

(when (executable-find "hunspell")
  (setq ispell-program-name "hunspell"
        ispell-dictionary "en_US")
  (add-hook 'text-mode-hook #'flyspell-mode)
  (add-hook 'prog-mode-hook #'flyspell-prog-mode))

(require 'flymake)
(require 'json)
(require 'subr-x)

(defvar-local ed-typos--process nil
  "Active typos process for this buffer, if any.")

(defun ed-typos--byte-column-to-position (line-number byte-offset)
  "Convert typos LINE-NUMBER and UTF-8 BYTE-OFFSET to a buffer position."
  (save-excursion
    (goto-char (point-min))
    (forward-line (1- line-number))
    (let ((remaining byte-offset)
          (end (line-end-position)))
      (while (and (> remaining 0) (< (point) end))
        (setq remaining
              (- remaining
                 (string-bytes
                  (encode-coding-string
                   (buffer-substring-no-properties (point) (1+ (point)))
                   'utf-8))))
        (forward-char 1))
      (point))))

(defun ed-typos--diagnostics (source output)
  "Convert typos JSONL in OUTPUT to Flymake diagnostics for SOURCE."
  (let (diagnostics)
    (with-current-buffer output
      (goto-char (point-min))
      (while (not (eobp))
        (let ((line (buffer-substring-no-properties
                     (line-beginning-position) (line-end-position))))
          (unless (string-empty-p line)
            (condition-case nil
                (let* ((item (json-parse-string line :object-type 'alist
                                                :array-type 'list :null-object nil))
                       (kind (alist-get 'type item)))
                  (when (equal kind "typo")
                    (let ((line-number (alist-get 'line_num item))
                          (offset (alist-get 'byte_offset item))
                          (word (alist-get 'typo item))
                          (fixes (alist-get 'corrections item)))
                      (when (and (integerp line-number) (> line-number 0)
                                 (integerp offset) (>= offset 0)
                                 (stringp word))
                        (with-current-buffer source
                          (let* ((start (ed-typos--byte-column-to-position
                                         line-number offset))
                                 (end (min (point-max) (+ start (length word))))
                                 (suggestion (if fixes
                                                 (format " (try: %s)"
                                                         (mapconcat #'identity fixes ", "))
                                               "")))
                            (push (flymake-make-diagnostic
                                   source start end :warning
                                   (concat "typos: " word suggestion))
                                  diagnostics)))))))
              (error nil))))
        (forward-line 1)))
    (nreverse diagnostics)))

(defun ed-typos-flymake (report-fn &rest _args)
  "Asynchronously report buffer-local typos through Flymake."
  (let ((old-process ed-typos--process))
    (setq ed-typos--process nil)
    (when (and (processp old-process) (process-live-p old-process))
      (delete-process old-process)))
  (let ((executable (executable-find "typos")))
    (if (or (not executable) (not buffer-file-name)
            (file-remote-p buffer-file-name)
            (> (buffer-size) 500000))
        (funcall report-fn nil)
      (let* ((source (current-buffer))
             (tick (buffer-chars-modified-tick))
             (output (generate-new-buffer " *ed-typos-json*")))
        (condition-case err
            (let ((process
                   (make-process
                    :name "ed-typos" :buffer output
                    :command (list executable "--format" "json" "-")
                    :connection-type 'pipe :noquery t
                    :coding 'utf-8-unix
                    :sentinel
                    (lambda (proc _event)
                      (when (memq (process-status proc) '(exit signal))
                        (unwind-protect
                            (when (and (buffer-live-p source)
                                       (eq proc (buffer-local-value
                                                 'ed-typos--process source)))
                              (with-current-buffer source
                                (setq ed-typos--process nil)
                                (when (= tick (buffer-chars-modified-tick))
                                  (funcall report-fn
                                           (if (and (eq (process-status proc) 'exit)
                                                    (memq (process-exit-status proc) '(0 2)))
                                               (ed-typos--diagnostics source output)
                                             nil)))))
                          (when (buffer-live-p output)
                            (kill-buffer output))))))))
              (setq ed-typos--process process)
              (process-send-string
               process (buffer-substring-no-properties (point-min) (point-max)))
              (process-send-eof process))
          (error
           (when (buffer-live-p output) (kill-buffer output))
           (message "ed: typos failed: %s" (error-message-string err))
           (funcall report-fn nil)))))))

(defun ed-typos-enable ()
  "Enable automatic source-code typo checking for this buffer."
  (when (and buffer-file-name (executable-find "typos"))
    (add-hook 'flymake-diagnostic-functions #'ed-typos-flymake nil t)
    (flymake-mode 1)))

(add-hook 'prog-mode-hook #'ed-typos-enable)
(add-hook 'conf-mode-hook #'ed-typos-enable)
(add-hook 'js-json-mode-hook #'ed-typos-enable)

;; Only Cargo-backed Rust buffers request automatic Eglot startup.
  (with-eval-after-load 'eglot
    ;; If you DO start Eglot manually, never let it reformat your buffer on save.
    (add-hook 'eglot-managed-mode-hook
              (lambda ()
                (remove-hook 'before-save-hook #'eglot-format-buffer t)
                ;; Eglot replaces the backend list when it takes over.
                (when (eglot-managed-p)
                  (ed-typos-enable))))
    ;; Concrete server programs, used only when you start Eglot yourself.
    (let ((cs (cond ((executable-find "csharp-ls")  '("csharp-ls"))
                    ((executable-find "OmniSharp")   '("OmniSharp" "-lsp"))
                    ((executable-find "omnisharp")   '("omnisharp" "-lsp")))))
      (when cs
        (add-to-list 'eglot-server-programs (cons 'csharp-mode cs))
        (when (fboundp 'csharp-ts-mode)
          (add-to-list 'eglot-server-programs (cons 'csharp-ts-mode cs)))))
    (when (executable-find "metals")
      (add-to-list 'eglot-server-programs '((scala-mode scala-ts-mode) "metals"))))

  (defun ed-eglot-start ()
    "Manually start Eglot (LSP) in the current buffer.
Use this for languages other than automatic Cargo-backed Rust buffers."
    (interactive)
    (require 'eglot)
    (call-interactively #'eglot))

(defcustom ed-rust-auto-eglot t
    "Automatically start rust-analyzer for local Cargo-backed Rust files.
The server may run Cargo checks and build scripts in the project."
    :type 'boolean
    :group 'ed)

  (with-eval-after-load 'project
    (add-to-list 'project-vc-extra-root-markers "Cargo.toml"))

  (defun ed-rust-setup ()
    "Use Cargo-aware diagnostics instead of checking a crate module alone."
    (when (and buffer-file-name
               (not (file-remote-p buffer-file-name))
               (locate-dominating-file buffer-file-name "Cargo.toml"))
      (remove-hook 'flymake-diagnostic-functions #'rust-ts-flymake t)
      (when ed-rust-auto-eglot
        (if (executable-find "rust-analyzer")
            (progn
              (require 'eglot)
              (eglot-ensure))
          (message "ed: install Rust diagnostics with rustup component add rust-analyzer")))))

  (defun ed--rust-treesit-grammar-install (grammar-dir)
    "Fetch the precompiled Rust tree-sitter grammar into GRAMMAR-DIR.
Verifies the download against `ed-rust-treesit-grammar-sha256' before
installing it, and always cleans up its own temporary files."
    (let ((zip-file (make-temp-file "ed-rust-treesit-" nil ".zip"))
          (library (if (eq system-type 'windows-nt)
                       "libtree-sitter-rust.dll" "libtree-sitter-rust.so"))
          (extract-dir (make-temp-file "ed-rust-treesit-" t)))
      (unwind-protect
          (progn
            (url-copy-file ed-rust-treesit-grammar-url zip-file t)
            ;; Trust only a download matching the pinned checksum.
            (let ((actual (with-temp-buffer
                            (insert-file-contents-literally zip-file)
                            (secure-hash 'sha256 (current-buffer)))))
              (unless (string-equal-ignore-case
                       actual ed-rust-treesit-grammar-sha256)
                (error "ed: Rust grammar download failed checksum verification")))
            (let ((engine (or (executable-find "pwsh")
                              (executable-find "powershell")
                              (error "ed: PowerShell is required to extract the Rust grammar"))))
              (unless (eq 0
                          (call-process
                           engine nil "*ed-grammar-extraction*" nil
                           "-NoLogo" "-NoProfile" "-Command"
                           (format
                            "$ErrorActionPreference = 'Stop'; Expand-Archive -LiteralPath '%s' -DestinationPath '%s' -Force"
                            (replace-regexp-in-string "'" "''" zip-file t t)
                            (replace-regexp-in-string "'" "''" extract-dir t t))))
                (error "ed: Rust grammar extraction failed; see *ed-grammar-extraction*")))
            (make-directory grammar-dir t)
            (copy-file (expand-file-name (concat "dist/" library) extract-dir)
                       (expand-file-name library grammar-dir)
                       t))
        (ignore-errors (delete-file zip-file))
        (ignore-errors (delete-directory extract-dir t)))))

  (use-package rust-ts-mode
    :ensure nil
    :init
    (require 'treesit)

    (unless (treesit-available-p)
      (error "ed: this Emacs build does not support tree-sitter"))

    (let ((grammar-dir (expand-file-name "tree-sitter/" ed-cache-dir)))
      (add-to-list 'treesit-extra-load-path grammar-dir)

      ;; Fetch the precompiled grammar once, then reuse the cached copy.
      (unless (treesit-language-available-p 'rust)
        (ed--rust-treesit-grammar-install grammar-dir))

      (unless (treesit-language-available-p 'rust)
        (error "ed: Rust tree-sitter grammar is unavailable")))

    :mode ("\\.rs\\'" . rust-ts-mode)
    :hook (rust-ts-mode . ed-rust-setup))

(use-package scala-mode
  :interpreter ("scala" . scala-mode))

;; Map .ts and .tsx files to the built-in js-mode
(add-to-list 'auto-mode-alist '("\\.ts\\'" . js-mode))
(add-to-list 'auto-mode-alist '("\\.tsx\\'" . js-mode))

(use-package powershell
  :commands (powershell-mode)
  :mode (("\\.ps1\\'"  . powershell-mode)
         ("\\.psm1\\'" . powershell-mode)
         ("\\.psd1\\'" . powershell-mode)))

;; JSON via built-in mode.
(add-to-list 'auto-mode-alist '("\\.json\\'" . js-json-mode))

(use-package yaml-mode
  :mode ("\\.ya?ml\\'"))

(use-package markdown-mode
  :mode ("\\.md\\'" "\\.markdown\\'")
  :config (setq markdown-fontify-code-blocks-natively t))

(require 'generic-x)

(define-generic-mode ed-kql-mode
  '("//")                                   ; line comments
  '("let" "where" "project" "project-away" "project-rename" "summarize"
    "extend" "join" "kind" "inner" "outer" "leftouter" "rightouter"
    "union" "order" "sort" "by" "asc" "desc" "take" "limit" "top"
    "distinct" "count" "countif" "sum" "sumif" "avg" "min" "max" "dcount"
    "make-series" "mv-expand" "mv-apply" "parse" "parse-where" "evaluate"
    "render" "range" "print" "as" "on" "and" "or" "not" "in" "has" "hasprefix"
    "hassuffix" "contains" "startswith" "endswith" "between" "matches" "regex"
    "ago" "now" "datetime" "timespan" "bin" "floor" "case" "iff" "iif"
    "isnull" "isnotnull" "isempty" "isnotempty" "toscalar" "todynamic"
    "tostring" "tolong" "toint" "todouble" "tolower" "toupper" "strcat"
    "split" "substring" "materialize" "invoke" "find" "search")
  '(("\\b[0-9]+\\.?[0-9]*\\b" . font-lock-constant-face)
    ("\"[^\"]*\"" . font-lock-string-face))
  '("\\.kql\\'" "\\.csl\\'" "\\.kusto\\'")
  nil
  "Simple generic major mode for Kusto Query Language (KQL) files.")

(use-package magit
  :bind ("C-x g" . magit-status)
  :config (setq magit-diff-refine-hunk 'all))

(defun ed-git-root (&optional directory)
    "Return the Git working-tree root containing DIRECTORY, or nil.

DIRECTORY defaults to `default-directory'."
    ;; Input: an Emacs directory name, or the current `default-directory'.
    ;; Output: an absolute directory name with a trailing slash, or nil.
    (let ((default-directory
           (file-name-as-directory
            (expand-file-name (or directory default-directory)))))
      (when (executable-find "git")
        (with-temp-buffer
          (when (eq 0
                    (process-file
                     "git" nil t nil
                     "rev-parse" "--show-toplevel"))
            (goto-char (point-min))
            (let ((root
                   (buffer-substring-no-properties
                    (line-beginning-position)
                    (line-end-position))))
              (unless (equal root "")
                (file-name-as-directory
                 (expand-file-name root)))))))))

(defun ed-git-cd-root ()
  "Change the current buffer's working directory to its Git root."
  (interactive)
  ;; `ed-git-root' is intentionally non-interactive, so this command provides
  ;; the user-facing error when there is no repository to move to.
  (let ((root (ed-git-root)))
    (unless root
      (user-error "Current directory is not inside a Git working tree"))
    (cd root)
    (message "ed: current directory is %s" root)))

(defun ed-git-tracked-files (&optional root)
    "Return tracked regular files in Git working tree ROOT.

The returned filenames are relative to ROOT."
    ;; Input: an optional repository root.
    ;; Output: repository-relative file names suitable for passing to tools
    ;; that run with `default-directory' bound to that root.
    (let* ((root (or root (ed-git-root)))
           (git (executable-find "git")))
      (unless git
        (user-error "git is not available on `exec-path'"))
      (unless root
        (user-error "Current directory is not inside a Git working tree"))

      (let ((default-directory root))
        (with-temp-buffer
          (let ((coding-system-for-read 'utf-8-unix))
            (unless (eq 0
                        (process-file
                         git nil t nil
                         "ls-files" "--cached" "-z"))
              (error "git ls-files failed in %s" root)))

          ;; Keep only files that are actually present in the current working
          ;; tree.  The Git index can still contain entries for files whose
          ;; working-tree copy is currently absent.
          (let ((files (split-string (buffer-string) "\0" t))
                tracked-files)
            (dolist (file files (nreverse tracked-files))
              (when (file-regular-p file)
                (push file tracked-files))))))))

(defun ed-git-etags-create ()
  "Create and visit TAGS for the current Git repository."
  (interactive)

  ;; Input: the repository containing `default-directory'.
  ;; Output: <repository-root>/TAGS, registered as the current tags table.
  (let* ((root (ed-git-root))
         (etags (executable-find "etags")))
    (unless root
      (user-error "Current directory is not inside a Git working tree"))
    (unless etags
      (user-error "etags is not available on `exec-path'"))

    (let* ((default-directory root)
           (files (ed-git-tracked-files root))
           (tags-file (expand-file-name "TAGS" root))
           (output-buffer (get-buffer-create "*ed-etags*")))

      (unless files
        (user-error "Git repository contains no tracked regular files"))

      ;; Keep diagnostic output available separately from the filename stream
      ;; sent to ETAGS.  If ETAGS fails, this buffer becomes the useful place
      ;; to inspect the reason.
      (with-current-buffer output-buffer
        (erase-buffer))

      (with-temp-buffer
        ;; ETAGS accepts "-" as a request to read file names from standard
        ;; input.  This avoids depending on shell expansion or command-line
        ;; length limits when a repository contains many files.
        (dolist (file files)
          (insert file "\n"))

        (let ((coding-system-for-write 'utf-8-unix)
              (status
               (call-process-region
                (point-min)
                (point-max)
                etags
                nil
                output-buffer
                nil
                "-")))
          (unless (eq status 0)
            (display-buffer output-buffer)
            (error
             "etags failed with exit status %s; see %s"
             status
             (buffer-name output-buffer)))))

      ;; A successful process exit should have produced TAGS in
      ;; `default-directory'.  Check that invariant before changing Emacs'
      ;; active tags table.
      (unless (file-exists-p tags-file)
        (error "etags succeeded but did not create %s" tags-file))

      (visit-tags-table tags-file)

      (when (buffer-live-p output-buffer)
        (kill-buffer output-buffer))

      (message
       "ed: created %s from %d tracked files"
       tags-file
       (length files)))))

(defvar ed-git-grep-history nil
  "Shared argument history for Git grep searches.")

(defun ed--git-grep (arguments &optional from-root)
  "Search using shell ARGUMENTS, from the Git root if FROM-ROOT is non-nil."
  (unless (executable-find "git")
    (user-error "git is not available on `exec-path'"))
  (let ((root (ed-git-root)))
    (unless root
      (user-error "Current directory is not inside a Git working tree"))
    ;; Compilation remembers this directory to resolve relative result paths.
    (let ((default-directory (if from-root root default-directory)))
      (compile
       (concat
        ;; Keep file:line:match output for next-error; ANSI color escapes can
        ;; break compilation's filename and line-number parsing.
        "git --no-pager -c core.quotePath=false grep "
        "--no-color --no-heading -rn "
        ;; Preserve shell syntax for options, quoted phrases, and file masks.
        arguments)))))

(defun ed-git-grep (arguments)
  "Recursively search tracked files under the current directory.
Display matches through `compile'; navigate with `next-error'.

Enter a term or regular expression.  Add -i to ignore case, or -F
for literal matching.  Quote phrases and file masks, for example:
  -i \"some text\" -- '*.html'"
  (interactive
   (list (read-shell-command
          "Search directory ([-i] term [-- 'mask']): "
          nil 'ed-git-grep-history)))
  (ed--git-grep arguments))

(defun ed-git-grep-root (arguments)
  "Recursively search tracked files throughout the current Git repository.
Search from the repository root without changing the current buffer's
working directory.  Arguments and navigation are as in `ed-git-grep'."
  (interactive
   (list (read-shell-command
          "Search repository ([-i] term [-- 'mask']): "
          nil 'ed-git-grep-history)))
  (ed--git-grep arguments t))

(require 'subr-x)

(defconst ed--ed-git-status-buffer "*ed Git Status*"
    "Buffer showing the ed configuration repository status.")

  (defconst ed--ed-git-push-buffer "*ed Git Push*"
    "Buffer showing staged changes and push output.")

  (defun ed--ed-git-root ()
    "Return the Git working-tree root containing the ed configuration."
    (unless (executable-find "git")
      (user-error "Git is not available on exec-path"))
    (or (ed-git-root user-emacs-directory)
        (user-error "ed configuration is not inside a Git working tree: %s"
                    user-emacs-directory)))

  (defun ed--ed-git-run (&rest args)
    "Run Git with ARGS in the ed checkout and return its combined output.
Signal an error on failure; never invoke a shell. Disable Git colors and
escape unusual filename bytes for terminal-safe status displays."
    (with-temp-buffer
      (let ((default-directory (ed--ed-git-root))
            (coding-system-for-read 'utf-8-unix))
        (let ((exit (apply #'process-file "git" nil t nil
                           (append '("-c" "color.ui=false"
                                     "-c" "core.quotepath=true")
                                   args))))
          (unless (equal exit 0)
            (error "git %s failed (%s): %s"
                   (car args) exit (string-trim (buffer-string))))
          (buffer-string)))))

  (defun ed--ed-git-save-modified ()
    "Save modified file-visiting buffers belonging to the ed checkout."
    (let ((root (ed--ed-git-root)))
      (save-some-buffers
       t
       (lambda ()
         (and buffer-file-name
              (buffer-modified-p)
              (file-in-directory-p buffer-file-name root))))))

  (define-derived-mode ed--ed-git-status-mode special-mode "ed Git"
    "Read-only mode for the ed configuration repository status.")

  (define-key ed--ed-git-status-mode-map (kbd "g") #'ed-ed-git-status)
  (define-key ed--ed-git-status-mode-map (kbd "p") #'ed-ed-git-push)

  (defun ed-ed-git-status ()
    "Show changed files in the ed configuration Git repository."
    (interactive)
    (ed--ed-git-save-modified)
    (let* ((root (ed--ed-git-root))
           (raw (ed--ed-git-run "status" "--porcelain=v1" "--branch"
                                 "--untracked-files=all"))
           (lines (split-string raw "\n" t))
           (branch (string-remove-prefix "## " (or (car lines) "unknown")))
           (changes (cdr lines))
           (stat (ed--ed-git-run "diff" "--stat" "HEAD"))
           (buffer (get-buffer-create ed--ed-git-status-buffer)))
      (with-current-buffer buffer
        (let ((inhibit-read-only t))
          (erase-buffer)
          (insert "ED CONFIGURATION - GIT STATUS\n"
                  "Repository: " root "\n"
                  "Branch:     " branch "\n\n"
                  "Changed files (XY = index/worktree):\n")
          (if changes
              (dolist (line changes)
                (insert "  " (substring line 0 2)
                        "  " (substring line 3) "\n"))
            (insert "  Working tree clean\n"))
          (insert "\n  M modified   A added   D deleted\n"
                  "  R renamed    ?? untracked\n"
                  "\nTracked file statistics:\n")
          (insert (if (string-empty-p stat)
                      "  No tracked-file changes.\n"
                    stat))
          (insert "\nBinary tracked changes appear as 'Bin' above.\n"
                  "Untracked files appear in the changed files list.\n"
                  "\ng: refresh   p: stage, commit and push   q: quit\n")
          (goto-char (point-min))
          (ed--ed-git-status-mode)))
      (pop-to-buffer buffer)))

  (defun ed-ed-git-push (&optional message-text)
    "Stage, commit, and push changes in the ed configuration repository.
Prompt for MESSAGE-TEXT; when empty, use a timestamped default.
Never pull, and stop immediately if a Git step fails."
    (interactive (list (read-string "Commit message (blank = timestamp): ")))
    (ed--ed-git-save-modified)
    (let* ((commit-text (if (string-empty-p (string-trim (or message-text "")))
                            (format "Configuration updated %s"
                                    (format-time-string "%Y-%m-%dT%H:%M (%a)"))
                          (string-trim message-text)))
           (changes (ed--ed-git-run "status" "--porcelain=v1"
                                     "--untracked-files=all"))
           (buffer (get-buffer-create ed--ed-git-push-buffer)))
      (if (string-empty-p changes)
          (progn
            (unless (yes-or-no-p "No new changes. Push existing commits? ")
              (user-error "Push cancelled"))
            (let ((output (ed--ed-git-run "push")))
              (with-current-buffer buffer
                (let ((inhibit-read-only t))
                  (erase-buffer)
                  (insert "Git push (no new commit)\n\n"
                          (if (string-empty-p output) "Push succeeded.\n" output))
                  (goto-char (point-min))
                  (special-mode)))
              (pop-to-buffer buffer)
              (message "ed: existing commits pushed")))
        (ed--ed-git-run "add" "-A")
        (let ((files (ed--ed-git-run "diff" "--cached" "--name-status"))
              (stat (ed--ed-git-run "diff" "--cached" "--stat")))
          (when (string-empty-p files)
            (user-error "Nothing staged for commit"))
          (with-current-buffer buffer
            (let ((inhibit-read-only t))
              (erase-buffer)
              (insert "ED CONFIGURATION - REVIEW STAGED CHANGES\n\n"
                      "Commit: " commit-text "\n\n"
                      files "\n" stat
                      "\nReview the staged files and binary markers before confirming.\n")
              (goto-char (point-min))
              (special-mode)))
          (pop-to-buffer buffer)
          (unless (yes-or-no-p "Commit ALL staged changes and push? ")
            (user-error "Cancelled; changes remain staged"))
          (let ((commit-output (ed--ed-git-run "commit" "-m" commit-text)))
            (with-current-buffer buffer
              (let ((inhibit-read-only t))
                (goto-char (point-max))
                (insert "\nCommit result:\n" commit-output)))
            (let ((push-output (ed--ed-git-run "push")))
              (with-current-buffer buffer
                (let ((inhibit-read-only t))
                  (goto-char (point-max))
                  (insert "\nPush result:\n"
                          (if (string-empty-p push-output)
                              "Push succeeded.\n"
                            push-output)))))
            (message "ed: configuration committed and pushed"))))))

(require 'eshell)
(setq eshell-directory-name (expand-file-name "eshell/" ed-cache-dir)
      eshell-history-file-name (expand-file-name "history" eshell-directory-name)
      eshell-history-size 5000
      eshell-hist-ignoredups t
      eshell-cmpl-ignore-case t
      eshell-scroll-to-bottom-on-input 'this)

;; 1) Startup: land in an Eshell in the directory ed launched from, but only
;;    when the user did not pass any file to open.
(defvar ed-start-dir nil
  "Directory supplied by the ed launcher.")
(defvar ed-launch-opened-file nil
  "Non-nil when the ed launcher supplied a file argument.")

(defun ed--open-startup-eshell ()
  (unless ed-launch-opened-file
    (let ((default-directory (or ed-start-dir default-directory)))
      (eshell))))
(add-hook 'emacs-startup-hook #'ed--open-startup-eshell)

;; 2) VS Code-style bottom terminal toggle on C-` (and C-c t as a safe alias
;;    for keyboard layouts where backtick is a dead key).
(defcustom ed-eshell-buffer-name "*ed-eshell*"
  "Dedicated buffer name for the toggling bottom Eshell."
  :type 'string :group 'ed)
(defcustom ed-eshell-height-ratio 0.28
  "Fraction of the frame height used by the bottom Eshell pane."
  :type 'number :group 'ed)

(defun ed--eshell-buffer ()
  "Return (creating if needed) the dedicated Eshell buffer, without stealing focus."
  (let ((eshell-buffer-name ed-eshell-buffer-name))
    (or (get-buffer ed-eshell-buffer-name)
        (save-window-excursion (eshell) (get-buffer ed-eshell-buffer-name)))))

(defun ed-eshell-toggle ()
  "Toggle a bottom Eshell pane at the frame's base, VS Code style."
  (interactive)
  (let* ((buf (ed--eshell-buffer))
         (win (get-buffer-window buf (selected-frame))))
    (if (window-live-p win)
        (condition-case _ (delete-window win) (error (bury-buffer buf)))
      (let* ((height (max window-min-height
                          (round (* (frame-height) ed-eshell-height-ratio))))
             (win (display-buffer-in-side-window
                   buf `((side . bottom) (window-height . ,height)))))
        (when (window-live-p win)
          (select-window win)
          (unless (eq major-mode 'eshell-mode) (eshell-mode)))))))

(global-set-key (kbd "C-`") #'ed-eshell-toggle)
(global-set-key (kbd "C-c t") #'ed-eshell-toggle)

(defun ed--eshell-command-timestamp ()
  "Display the local time and submitted command before Eshell output."
  (let ((command (buffer-substring-no-properties
                  eshell-last-input-start
                  (1- eshell-last-input-end))))
    (eshell-interactive-print
     (propertize
      (format "[%s] %s\n"
              (format-time-string "%H:%M:%S")
              command)
      'face 'shadow))))

(add-hook 'eshell-input-filter-functions
          #'ed--eshell-command-timestamp)

(defun ed--refresh-focus-modeline ()
  "Dim the mode-line a touch when no Emacs frame has focus."
  (ignore-errors
    (let ((focused (seq-some #'frame-focus-state (frame-list))))
      (set-face-attribute
       'mode-line nil :background
       (modus-themes-get-color-value (if focused 'bg-mode-line-active
                                       'bg-mode-line-inactive))))))
(when (fboundp 'modus-themes-get-color-value)
  (add-function :after after-focus-change-function
                #'ed--refresh-focus-modeline))

(defun ed-reload-config ()
  "Re-tangle and load init-config.org."
  (interactive)
  (let* ((init-dir (file-name-directory (or user-init-file default-directory)))
         (org-file (expand-file-name "init-config.org" init-dir)))
    (org-babel-load-file org-file)
    (message "ed: configuration reloaded.")))

(defun ed-open-config ()
  "Open the literate configuration for editing."
  (interactive)
  (let ((init-dir (file-name-directory (or user-init-file default-directory))))
    (find-file (expand-file-name "init-config.org" init-dir))))

(defun ed-copy-file-as-markdown ()
  "Copy the current file as a fenced Markdown block (handy for pasting to an LLM)."
  (interactive)
  (unless buffer-file-name
    (user-error "This buffer does not visit a file"))
  (let* ((path (file-truename buffer-file-name))
         (ext  (or (file-name-extension path) "text"))
         (body (buffer-substring-no-properties (point-min) (point-max))))
    (kill-new (format "%s:\n```%s\n%s\n```" path ext body))
    (message "Copied %s as Markdown" path)))

(defun ed-insert-date ()
  "Insert the current date as YYYY-MM-DD."
  (interactive)
  (insert (format-time-string "%Y-%m-%d")))

(defun ed-insert-file-name ()
  "Insert the current buffer's file name at point."
  (interactive)
  (insert (if buffer-file-name
              (file-name-nondirectory buffer-file-name)
            "")))

(defun ed-copy-full-path ()
  "Copy the current buffer's full path to the kill ring."
  (interactive)
  (if buffer-file-name
      (progn (kill-new (file-truename buffer-file-name))
             (message "Copied %s" buffer-file-name))
    (user-error "This buffer does not visit a file")))
