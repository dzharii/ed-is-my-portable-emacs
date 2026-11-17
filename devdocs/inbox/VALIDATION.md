# Windows validation

---

A00 Clean-machine bootstrap

---

Validated on Windows with neither `emacs` nor `runemacs` discoverable and with no runtime or download payloads beyond the repository's tracked placeholder files:

- declining the prompt returned exit code 2, downloaded nothing, and launched nothing;
- approving through `ed.cmd` downloaded GNU Emacs 30.2, verified SHA-256 `414D3A1A21147AF257EBD98BDD15976FDCB5ED0563F6DE89F76D4A4B5DAD9C72`, extracted through staging, wrote `runtime/current-bin.txt`, and continued into the local `runemacs.exe`;
- the downloaded executable reported GNU Emacs 30.2;
- a clean `%LOCALAPPDATA%` profile installed all 13 declared packages plus dependencies; a deliberately observed transient GNU ELPA failure succeeded through bounded retry.

---

B00 PATH safety

---

`tools/Test-PathSafety.ps1` passed against isolated temporary HKCU registry keys for:

- byte-for-byte preservation of `%JAVA_HOME%` and `%USERPROFILE%` references;
- preservation of both `REG_EXPAND_SZ` and `REG_SZ`;
- idempotent, case-insensitive, trailing-slash-insensitive duplicate handling;
- recognition of a literal path equivalent to an existing expandable entry;
- no mutation under `-WhatIf`;
- rejection of unsupported registry value types without rewriting them.

The real user PATH was captured before and after both refusal-flow tests. Its type, 2,332-character raw value, and embedded references remained exactly unchanged.

---

C00 Visible user acceptance

---

The included Windows automation tools were used against the repository runtime's verified PID, with foreground-window validation before input:

- opened `work\path with spaces\uat file.txt`;
- restored and maximized the window, clicked inside the editor, typed a sentence, saved with `C-x C-s`, and verified the bytes on disk;
- opened `devdocs\inbox\unicode-test.txt` and visually checked Latin, Greek, Cyrillic, math, symbols, battery, emoji, and CJK glyphs;
- launched bare `ed` from a directory containing spaces and landed in Eshell at that exact directory;
- toggled the dedicated bottom terminal open and closed with `C-c t`;
- captured screenshots after each important state.

Generated profiles, screenshots, archives, and runtimes are intentionally ignored by Git.

---

D00 Linux validation

---

Exercised on Debian 13 x86_64 with PowerShell 7.7.0 and no system Emacs:

- declining installation through `ed.sh` returned 2 and created no runtime;
- scripted approval downloaded the community Emacs 30.2 AppImage, verified its
  pinned SHA-256, extracted through staging without sudo or FUSE, and recorded
  the relative runtime location;
- the final Lucid build verified as
  `9bce97b2f3638d9d74181d0ff6a8a8da79368aafe27727d6cd8519f1502aa31d`;
- a clean XDG profile installed all required packages and the verified Linux
  Rust grammar; real GUI startup reported Emacs 30.2 and no init error;
- native typos 1.47.0 and locally built Hunspell 1.7.3 installed successfully,
  including the pinned LibreOffice dictionary;
- file and directory names containing spaces, double quotes, and Unicode
  survived argument passing; file startup selected the requested buffer;
- directory and bare-command startup landed in Eshell at the requested or
  invocation directory; the bottom Eshell toggle opened and closed;
- real PTY sessions covered `-Terminal` with both files and directories and
  automatic terminal mode without a graphical display;
- `add-to-path.sh -Yes` installed the actual user-local `ed` and `ed-typos`
  symlinks; running `ed` with the runtime temporarily moved aside approved,
  verified and re-extracted the cached archive, then continued into Emacs;
- warm installation and spelling checks reused local files; the regression
  scripts passed for platform discovery, stale records, safe/idempotent user
  command links, spelling provisioning, and failure handling;
- PowerShell scripts and the website's PowerShell bootstrap parsed, all shell
  wrappers passed `sh -n`, Lisp passed `check-parens`, and Org tangling kept the
  generated configuration synchronized.

Startup stderr, `*Messages*`, and `*Warnings*` were inspected under ignored
`temp/`. The initial GTK AppImage exposed host IBus/bundled GLib incompatibility;
switching the pinned build to Lucid removed those warnings. Clean package
compilation produced an upstream warning that `embark-consult` was not yet
installed; the package then installed successfully. Warm GUI/terminal startup
and bootstrap continuation reported no startup errors or warnings.

Windows-native registry and GUI tests were not rerun on this Linux host.
Windows runtime-name selection was exercised using offline fixtures, and the
existing Windows installer, wrapper, spelling pins, and registry paths remain.
