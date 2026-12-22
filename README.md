![Hyprsimple Fajr](assets/banner.png)

# Hyprsimple Fajr

**Hyprsimple, reimagined.**

A community-driven fork of [Hyprsimple](https://github.com/rizukirr/hyprsimple), bringing a **CLI-first + minimal Quickshell (Bar + Command Palette)** architecture, modular defaults, optional Extras, and a fresh experience to Arch Linux + Hyprland.

> [!WARNING]
> **Release Candidate (Pre-Release) — Testing Only**
>
> Hyprsimple Fajr is currently in Release Candidate preparation based on version `0.5.1`. Real-hardware installation testing is still required, and several known issues remain open. Do not install it on a critical production machine without a backup.

---

## 🌙 About

Hyprsimple Fajr is an independent community fork of [Hyprsimple](https://github.com/rizukirr/hyprsimple), originally created by [rizukirr](https://github.com/rizukirr).

Building on the original Arch Linux + Hyprland foundation, Fajr streamlines default packages, separates optional tools into **Fajr Extras**, pairs a lightweight Quickshell Bar and Command Palette with CLI-first tooling, and provides a single-command modular installer (`./install.sh`).

## ✨ Features & Highlights

### CLI-First + Minimal Quickshell
- **Status Bar & Popups** — Lightweight Quickshell bar with workspaces, clock/calendar, system stats (CPU/RAM), audio (mic/volume), network, Bluetooth, notifications, keep-awake, battery, power menu, app launcher, clipboard history, screen recording controls, and keybindings viewer.
- **Customizable Bar & Settings** — Categorized Settings `SidePanel` (`SUPER + ,`) and interactive **Edit Bar** drag-and-drop mode with widget catalog, fixed/flex spacers, and left/center/right zones.
- **Command Palette (`SUPER + SHIFT + P`)** — Fast, searchable overlay (`qs ipc call commandPalette toggle`) with zero background polling or thumbnails. Filters commands by title, description, command, or ID; executes non-terminal actions directly via `Process` and opens interactive commands in `${TERMINAL:-ghostty}`.
- **Central CLI Command Registry (`fajr-commands`)** — Backed by `.local/bin/fajr-commands.sh` (`--json` / `--list`), registering 21 built-in Fajr CLI commands. Extend or override entries in `~/.config/quickshell/commands.json` without modifying the shell.
- **Plugin System** — External Quickshell widget/panel/service loader (`fajr-plugin`) with three bar slots (`left`, `center`, `right`) and isolated failure handling.

### 1-Wallpaper-to-Theme Creator & Theming
- **41 Built-in Themes + User Themes** — Template-driven theming for Hyprland, Hyprlock, Ghostty, btop, GTK, and Quickshell with live reload and circular reveal transition.
- **Create Themes from a Single Wallpaper (`fajr-new-theme`)** — Extracts a normalized palette using `matugen` (preferred) or `wallust` (fallback), saves `wallpaper.<ext>`, `palette.json`, and `theme.lua` under `~/.config/hypr/user/themes/<name>/`, and applies it automatically.
  ```bash
  # Interactive mode (also launched from the Command Palette)
  fajr-new-theme --interactive

  # Direct CLI usage
  fajr-new-theme [--no-apply] [--mode dark|light] <theme-name> <path-to-wallpaper>
  ```
- **Safe Theme Loading** — `hyprland.lua` wraps `theme-active.lua` loading in `pcall`, so a broken or missing user theme notifies cleanly instead of crashing the compositor.
- **Dual-Directory Scanning** — Theme picker, switcher, delivery, wallpaper switcher, and updater scan both built-in and user themes seamlessly (user themes shadow same-named built-ins).

### System & Installer
- **Single-Command Modular Installer** — Run `./install.sh` once to install packages, copy configs and helper scripts, configure GPU support (NVIDIA, Vulkan, Intel video decode), enable Hyprland user services, initialize the Quickshell bar & theme, install Fileman, Fluent icons, and Bibata-Modern-Ice cursor, and optionally add recommended extras.
- **Streamlined Defaults** — Focused default desktop stack with lighter AUR requirements (`wl-screenrec-git` only).
- **Update Channels & Modes** — `fajr-update` (`hyprsimple-update.sh`) supports release tags, branch switching, `--stable`, `--check`, `--full`, and `--no-config` modes, plus unattended timestamped migrations.
- **Shell Parity** — Consistent `fajr-*` aliases across **bash**, **zsh**, and **fish** alongside the legacy `hyprsimple-*` scripts.

## ⌨️ Key Bindings (Highlights)

| Shortcut | Action |
|---|---|
| `SUPER + SHIFT + P` | Open Command Palette |
| `SUPER + A` | App Launcher |
| `SUPER + ,` | Settings Panel |
| `SUPER + T` | Terminal (Ghostty) |
| `SUPER + SHIFT + T` | Theme Switcher |
| `SUPER + SHIFT + W` | Wallpaper Picker |
| `SUPER + V` | Clipboard History |
| `SUPER + R` | Record Screen |
| `Print` | Screenshot (smart picker) |
| `SUPER + /` | Show All Keybindings |
| `SUPER + ESCAPE` | Power Menu |
| `CTRL + ESCAPE` | Toggle Bar Visibility |

## 🖥️ Default Applications

| Category | Application |
|---|---|
| Terminal | Ghostty |
| Editor | Zed (`zeditor`) |
| File Manager | Fileman (installed automatically by `./install.sh` with portal deps) |
| Browser | Firefox |
| Icon Theme | Fluent (`Fluent-dark`, application icons; bar/Quickshell icons remain Fajr's) |
| Cursor Theme | Bibata-Modern-Ice (installed automatically by `./install.sh`, including Hyprcursor) |
| Shell Prompt | Starship |
| System Info | Fastfetch |

See [packages.txt](packages.txt) and [aur-packages.txt](aur-packages.txt) for the full default package lists.

## 📦 Installation (Arch Linux)

> [!CAUTION]
> Arch Linux only. Run as a normal user (not `root`). Real-hardware testing of the RC installer is still pending.

```bash
# 1. Clone the repository
git clone https://github.com/khidir0mmku/hyprsimple-fajr.git
cd hyprsimple-fajr

# 2. Run the installer (everything runs in one command)
./install.sh

# Optional flags:
# ./install.sh --interactive      # Confirm each package operation
# ./install.sh --session-entry    # Add a Hyprsimple login screen entry
```

**What `./install.sh` does automatically:**

- Installs official packages ([packages.txt](packages.txt)) and AUR packages ([aur-packages.txt](aur-packages.txt)).
- Copies `~/.config/*` (backing up any existing files first) and installs helper scripts into `~/.local/bin/`.
- Configures GPU support (NVIDIA, Vulkan, Intel video decode) and enables Hyprland user services (`pipewire`, `hyprpaper`, `hyprpolkitagent`, `hyprsunset`, `battery-monitor`, audio auto-switch).
- Initializes the default `hyprsimple` theme, shell integration, Fileman, Fluent icon theme, Bibata-Modern-Ice cursor, and offers optional recommended extras.

After installation completes, log out and log back into Hyprland. Update anytime with `fajr-update`.

**Bootstrap (for existing installs migrating to Fajr):**

```bash
curl -fsSL https://raw.githubusercontent.com/khidir0mmku/hyprsimple-fajr/main/bootstrap.sh | bash
```

## 🛠️ Core CLI Commands

Available as aliases in bash, zsh, and fish after installation:

| Command | Description |
|---|---|
| `fajr-commands` | List registered commands (`--json` default, `--list` TSV) for the Command Palette |
| `fajr-new-theme` | Create and apply a user theme from a single wallpaper (`matugen` / `wallust`) |
| `fajr-update` | Update checkout, packages, configs, and run migrations |
| `fajr-migrate` | Run pending migrations |
| `fajr-plugin` | Manage external Quickshell plugins |
| `fajr-extras` | List, install, or remove optional Fajr Extras packages |
| `fajr-debug` | Collect diagnostic information |
| `fajr-restart-bar` | Start, restart (`--if-running`), or toggle (`--toggle`) the Quickshell bar |
| `fajr-theme-picker` | Print available built-in and user themes |
| `fajr-refresh-config` | Refresh a user-owned config file with backup and diff |
| `fajr-record-menu` | Open screen recording controls |
| `fajr-clipboard-menu` | Open clipboard history panel |
| `fajr-network-setup` | Configure networking setup |
| `fajr-session` | Manage session helper actions |
| `fajr-uninstall` | Uninstall Hyprsimple Fajr |

## 🧩 Fajr Extras

Optional packages are **not** installed by default. After installation (in a new shell), use the `fajr-extras` alias (or run `./bin/fajr-extras` directly from the checkout):

```bash
fajr-extras list
fajr-extras categories
fajr-extras list theme
fajr-extras install matugen
fajr-extras remove matugen
```

Categories in [extras/catalog/](extras/catalog/):
- `cli` — `btop`, `lsd`, `bat`, `zoxide`, `fzf`, `ripgrep`, `inxi`
- `dev` — `lazygit`
- `fonts` — `ttf-iosevka-nerd`, `noto-fonts-cjk`
- `theme` — `nwg-look`, `kvantum`, `gnome-themes-extra`, `matugen`, `wallust`
- `tools` — `cpupower`, `ffmpeg`, `noise-suppression-for-voice` (AUR)

Recommended extras (`btop`, `nwg-look`, and HyprMod) are offered at the end of `./install.sh` and can be skipped or installed later. See [extras/README.md](extras/README.md) for details.

## ⚠️ Known Issues (Release Candidate)

- **Plugin & real-Quickshell tests require Quickshell** — `test/plugin-manager-test.sh` passes, while `test/plugin-loader-test.sh` and `test/bar-restart-real-qs-test.sh` skip when `qs` is not installed.
- **Hotspot test (`dnsmasq`) unresolved** — `test/hotspot-removal-test.sh` expects `dnsmasq` in `packages.txt` for NetworkManager's shared mode, whereas Fajr's trimmed `packages.txt` intentionally omits `dnsmasq`.
- **Legacy `install.sh` & package list test drift** — Several older upstream tests still inspect the monolithic `install.sh` (prior to its split into `install/*.sh`) and upstream package names (`yaru-icon-theme`, `btop`, `ripgrep`, etc.) moved to Fajr Extras or source installers.
- **Real-hardware installation testing required** — End-to-end verification on bare-metal Arch Linux hardware (including GPU detection and Hyprland session startup) is still in progress.
- **License file pending** — No `LICENSE` file is currently present in this repository (nor in upstream `rizukirr/hyprsimple`). Licensing must be confirmed before a public release.

## 📌 Release Candidate Status

| Component | Status |
|---|---|
| Base Version | `0.5.1` (no Fajr release tag yet) |
| CLI-First Quickshell (Bar + Command Palette) | Implemented |
| 1-Wallpaper-to-Theme Creator (`fajr-new-theme`) | Implemented |
| Customizable Bar & Edit Bar Drag-and-Drop | Implemented |
| Default Stack & Fajr Extras | Implemented |
| Single-Command Installer (`./install.sh`) | Stabilized (bare-metal test in progress) |
| Documentation | Updated (RC) |
| Static Analysis (ShellCheck) | Passing on modified/new scripts; legacy findings remain in untouched files |
| Real-Hardware Validation | In Progress |
| Public Release & Tag | Not Published |

## 🙏 Credits

Hyprsimple Fajr is based on [Hyprsimple](https://github.com/rizukirr/hyprsimple) by [rizukirr](https://github.com/rizukirr).

## 📄 License

Pending confirmation. No `LICENSE` file is currently included in this repository (upstream `rizukirr/hyprsimple` also does not include a `LICENSE` file). Please confirm licensing terms before redistributing or tagging a public release.
