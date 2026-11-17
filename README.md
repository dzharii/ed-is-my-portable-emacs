# ed portable Emacs for Windows and Linux

---

A00 Purpose

---

This repository keeps the launcher, installer, portable runtime, and Emacs configuration in predictable locations. Clone it on Windows or Linux, register the launcher once, then run `ed` from any directory. If neither a repository runtime nor an Emacs executable on PATH is available, `ed` explains the portable install and asks before downloading Emacs. The separate spelling tools are automatically provisioned on launch.

The installer defaults to Emacs 30.2. Windows uses GNU's official ZIP; Linux x86_64 uses a pinned, SHA-256-verified community AppImage from [blahgeek/emacs-appimage](https://github.com/blahgeek/emacs-appimage). It is extracted locally, so neither sudo nor FUSE is required. The Lucid/X11 variant avoids bundled GTK versus host input-method library conflicts; Wayland desktops need XWayland. Existing Emacs installations should be version 30 or newer.

On Windows, another two-part release can be selected with `-Version`, for example `install.cmd -Version 30.1`. Linux currently pins 30.2; changing it requires updating the release URL and checksum in `install.ps1`.

---

B00 Repository layout

---

| Path | Role |
| --- | --- |
| `ed.ps1`, `ed.cmd`, `ed.sh` | Shared launcher, Windows wrapper, Linux wrapper. |
| `install.ps1`, `install.cmd`, `install.sh` | Verified Emacs download, extraction, and optional user command setup. |
| `install-spelling.ps1`, `.cmd`, `.sh` | Hunspell, US dictionary, and typos installation. |
| `ed-typos.ps1`, `.cmd`, `.sh` | Run the pinned portable typos as a standalone command. |
| `add-to-path.ps1`, `.cmd`, `.sh` | Standalone, current-user-only command setup. |
| `lib/` | Shared runtime discovery, platform handling, spelling, and Windows registry PATH safety. |
| `emacs-init/` | `early-init.el`, `init.el`, and the literate configuration. |
| `runtime/` | Portable Emacs and spelling tool installations. Ignored by Git. |
| `downloads/` | Downloaded archives, checksums, and Hunspell build log. Ignored by Git. |
| `temp/` | Throwaway validation profiles, fixtures, and logs. Ignored by Git. |
| `tools/` | Launcher and spelling regression checks, Windows PATH tests, and Windows GUI utilities. |
| `docs/` | Static website source configured for [ed.awwtools.com](https://ed.awwtools.com/). |
| `devdocs/inbox/` | Review notes, PATH design, font guidance, validation evidence, and next steps. |

---

C00 Quick start

---

**Windows**, from the cloned repository:

```bat
add-to-path.cmd
```

Approve the current-user PATH change, open a new terminal, go to any project, and run:

```bat
ed
```

If no usable Emacs is available, the first run explains that GNU Emacs 30.2 is needed and asks before downloading. Approval downloads the GNU checksum file and downloads or reuses a matching complete Windows ZIP in `downloads/`, verifies SHA-256, extracts through staging into `runtime/`, and continues directly into Emacs with this repository's configuration.

To keep PATH untouched, run `ed.cmd` from the repository root instead.

**Linux x86_64** requires PowerShell 7 (`pwsh` on PATH), Bash, and standard
Linux utilities (`readlink`, `tar`, `chmod`). From the cloned repository:

```sh
./add-to-path.sh
ed
ed /path/to/project
ed "/path/with spaces/README.md"
ed -Terminal
```

Command setup creates `~/.local/bin/ed` and `~/.local/bin/ed-typos` symlinks to
the `.sh` entry points; it never replaces existing commands or edits your shell
profile. If `~/.local/bin` is not on PATH, it prints the line to add to your
profile. This intentionally shadows the traditional Unix `ed` only in your
user PATH, without touching `/usr/bin/ed`.

To leave command setup untouched, run `./ed.sh` directly. The bundled Linux
build automatically uses terminal mode without an X11/XWayland `DISPLAY`;
a system Emacs can also use `WAYLAND_DISPLAY`. `-Terminal` forces terminal
mode in a graphical session. Terminal mode stays attached and returns Emacs's
exit code. Graphical mode opens a separate window.

The `.sh` files only delegate to PowerShell. All launcher and installer logic
is shared with Windows in the `.ps1` files.

---

D00 Explicit install

---

`install.cmd` performs the same verified portable installation without launching Emacs:

```bat
install.cmd
```

On Linux, use `./install.sh` (or `pwsh -NoProfile -File ./install.ps1`).
`-Force` and `-SkipPathPrompt` work on both platforms. `-Mirror` only selects
Windows GNU mirrors; Linux uses its pinned GitHub release.

The default Windows mirror order is the GNU redirector, the Berkeley mirror, the Waterloo mirror, and the main GNU server. A preferred starting mirror can be selected without losing fallback behavior:

```bat
install.cmd -Mirror Berkeley
install.cmd -Mirror Waterloo
install.cmd -Mirror GNU
```

To replace an existing installation of the same version:

```bat
install.cmd -Force
```

To leave PATH untouched without showing the PATH prompt:

```bat
install.cmd -SkipPathPrompt
```

---

E00 Launch

---

From the repository root:

```bat
ed.cmd
```

From any directory after adding the repository root to PATH:

```bat
ed
```

Open a directory or file:

```bat
ed C:\work\project
ed C:\work\project\README.md
```

The launcher first uses `runtime/current-bin.txt`, then searches `runtime/`, then falls back to an Emacs executable already present on PATH. The approval-driven bootstrap runs only when none of those locations provides Emacs. Declining starts no download, installs nothing, launches nothing, and returns exit code 2.

---

F00 Configuration workflow

---

Normal startup loads `emacs-init/init-config.el` directly. The source is `emacs-init/init-config.org`. After editing the Org file, run `M-x ed-reload-config`; this tangles and reloads the generated Lisp file.

Rust files inside Cargo projects automatically use Eglot with `rust-analyzer`
for project-aware diagnostics, including dependencies and sibling modules.
Install it for the project's toolchain with `rustup component add rust-analyzer`.
Set `ed-rust-auto-eglot` to `nil` to keep startup manual. Other languages remain
opt-in. On Windows, launch `ed` from a Visual Studio developer shell when Cargo
build scripts require MSVC.

Package, native compilation, backup, auto-save, Custom, and history data are written under `%LOCALAPPDATA%\emacs-ed` on Windows, or `$XDG_CACHE_HOME/emacs-ed` (default `~/.cache/emacs-ed`) on Linux, rather than into the Git repository. Any missing required ELPA package is installed during startup with bounded retry for transient network failures. Rust grammar downloads select a pinned `.dll` on Windows or `.so` on Linux.

---

G00 Unicode, emoji, and battery display

---

No separate font installation is required on supported Windows systems. The configuration selects the first installed family from Cascadia Mono, Cascadia Code, JetBrains Mono, Consolas, and Fira Code, leaving Emacs' default in place if none is available. It assigns the Windows-provided `Segoe UI Symbol` and `Segoe UI Emoji` families when installed. It also enables Emacs' built-in battery display when Windows exposes a battery status provider.

Open [`devdocs/inbox/unicode-test.txt`](devdocs/inbox/unicode-test.txt) to verify symbols and emoji. Additional font guidance is in [`devdocs/inbox/FONTS.md`](devdocs/inbox/FONTS.md).

On Linux, the font list also includes DejaVu Sans Mono and Liberation Mono;
Noto Color Emoji is used when installed. Missing font families are skipped.

---

H00 PATH safety

---

On Windows, `add-to-path.ps1` and the installer's optional PATH action modify only `HKCU\Environment\Path`. They read the raw registry value with `DoNotExpandEnvironmentNames`, preserve `REG_SZ` versus `REG_EXPAND_SZ`, avoid duplicates (including expanded equivalents), enforce the Windows length limit, verify the exact value after writing, and never touch the system PATH.

Only the stable repository root is added. Version-specific Emacs `bin` directories stay out of PATH, so changing the portable runtime does not require another PATH edit.

On Linux, only the two user-local launcher symlinks are created, after confirmation.
No registry, system PATH, shell profile, or system executable is modified.

---

I00 Security boundaries

---

SHA-256 verification detects corruption and a mismatched archive. It does not provide the same publisher-authentication guarantee as verifying GNU's detached GPG signatures with a trusted signing key. GPG signature verification remains a recommended future enhancement.

The Linux Emacs binary is a community build, not an official GNU binary. Its
release and SHA-256 are pinned in `install.ps1`, rather than trusting a mutable
latest-release URL. Linux support targets glibc-based x86_64 distributions;
Alpine/musl and ARM Emacs bootstrap are not currently supported.

The installer never performs a machine-wide installation and never writes the system PATH.

---

J00 Automatic spelling

---

`ed.cmd` automatically provisions pinned Hunspell, the LibreOffice `en_US`
dictionaries, and `typos` if they are missing. Executables are cached
under `runtime/`, archives under `downloads/`; repeat launches only check the
expected local files, without network access, hashing, recursive scans or an
installer lock. Upgrade the version and matching archive SHA-256 together at
the top of `lib/Ed.Spelling.ps1`; archive names, URLs and runtime paths follow
automatically, including for `ed-typos.cmd`. Change `EdDictionaryCommit` to
update the dictionary; each revision gets its own folder. Dictionary files come
from a fixed LibreOffice Git commit over HTTPS, with basic structural checks.
The installer does not require Node.js, Cargo, Rust, administrator access,
or any persistent PATH change. An unavailable download warns and lets Emacs
launch without the missing spelling tool.

To install independently or scan a directory from Windows CMD:

```bat
install-spelling.cmd
ed-typos.cmd .
```

To install just one tool:

```bat
install-spelling.cmd -Tool Hunspell
install-spelling.cmd -Tool Typos
```

On Linux, use `./install-spelling.sh` and `./ed-typos.sh` with the same
arguments (or `ed-typos` after user command setup). Native `typos` is downloaded
with a pinned checksum. Hunspell uses an existing `hunspell` when available;
otherwise it builds verified Hunspell 1.7.3 source privately using `make`,
`g++`, and `tar`, without installing system packages. The build log is
`downloads/hunspell-build.log`. If those optional tools are absent, Emacs still
starts and the launcher explains how to retry spelling setup.

The literate `emacs-init/init-config.org` config enables Flyspell for prose and
for comments/strings in source files, plus automatic asynchronous `typos`
diagnostics in programming/configuration buffers through Emacs Flymake.
Because Eglot has a single language-server connection per buffer, this uses
Flymake directly rather than auto-starting `typos-lsp`, preserving existing
on-demand language server operation (`M-x ed-eglot-start`). In a source buffer,
view warnings using `M-x flymake-show-buffer-diagnostics`. For project-specific
false-positive suppression, add `_typos.toml` to that project's root.
Correction shortcuts and CLI preview/apply examples are in the **Spelling**
section of `emacs-init/init-config.org`.
