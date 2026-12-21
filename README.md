![Hyprsimple Fajr](assets/banner.png)

# Hyprsimple Fajr

**Hyprsimple, reimagined.**

A community-driven fork of [Hyprsimple](https://github.com/rizukirr/hyprsimple), bringing modular defaults, optional Extras, and a fresh experience to Arch Linux + Hyprland.

> [!WARNING]
> **Release Candidate (Pre-Release) — Testing Only**
>
> Hyprsimple Fajr is currently in Release Candidate preparation based on version `0.5.1`. Real-hardware installation testing is still required, and several known issues remain open. Do not install it on a critical production machine without a backup.

---

## 🌙 About

Hyprsimple Fajr is an independent community fork of [Hyprsimple](https://github.com/rizukirr/hyprsimple), originally created by [rizukirr](https://github.com/rizukirr).

Building on the original Arch Linux + Hyprland foundation, Fajr streamlines default packages, separates optional tools into **Fajr Extras**, and provides a single-command modular installer (`./install.sh`).

## ✨ Goals & Highlights

- **Single-Command Installer** — Run `./install.sh` once to install packages, copy configs and helper scripts, enable Hyprland user services, initialize the Quickshell bar & theme, install Fileman and Fluent icons, and optionally add recommended extras.
- **Streamlined Defaults** — Focused default desktop stack with lighter AUR requirements (`wl-screenrec-git` only).
- **Fajr Extras** — Opt-in catalog for CLI utilities, dev tools, fonts, themes, and system extras.
- **Rebranded CLI Wrappers** — `fajr-update`, `fajr-migrate`, `fajr-debug`, `fajr-plugin`, and `fajr-extras` aliases across bash, zsh, and fish alongside the existing `hyprsimple-*` scripts.
- **Customization & Usability** — Everyday workflow refinements built on Quickshell, Hyprland, and template-driven theming.

## 🖥️ Default Applications

| Category | Application |
|---|---|
| Terminal | Ghostty |
| Editor | Zed (`zeditor`) |
| File Manager | Fileman (installed automatically by `./install.sh` with portal deps) |
| Browser | Firefox |
| Icon Theme | Fluent (`Fluent-dark`, application icons; bar/Quickshell icons remain Fajr's) |
| Cursor Theme | Bibata-Modern-Ice (installed automatically by `./install.sh`) |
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
- Initializes the default `hyprsimple` theme, shell integration, Fileman, Fluent icon theme, and offers optional recommended extras.

After installation completes, log out and log back into Hyprland. Update anytime with `fajr-update`.

**Bootstrap (for existing installs migrating to Fajr):**

```bash
curl -fsSL https://raw.githubusercontent.com/khidir0mmku/hyprsimple-fajr/main/bootstrap.sh | bash
```

## 🧩 Fajr Extras

Optional packages are **not** installed by default. After installation (in a new shell), use the `fajr-extras` alias (or run `./bin/fajr-extras` directly from the checkout):

```bash
fajr-extras list
fajr-extras categories
fajr-extras list cli
fajr-extras install btop
fajr-extras remove btop
```

Categories in [extras/catalog/](extras/catalog/): `cli`, `dev`, `fonts`, `theme`, `tools`.

Recommended extras (`btop`, `nwg-look`, and HyprMod) are offered at the end of `./install.sh` and can be skipped or installed later. See [extras/README.md](extras/README.md) for details.

## ⚠️ Known Issues (Release Candidate)

- **ShellCheck not yet run** — `shellcheck` is not installed in the current test environment, so full static shell analysis is still pending.
- **Plugin loader test requires Quickshell** — `test/plugin-manager-test.sh` passes, while `test/plugin-loader-test.sh` skips when Quickshell is not installed.
- **Hotspot test (`dnsmasq`) unresolved** — `test/hotspot-removal-test.sh` expects `dnsmasq` in `packages.txt` for NetworkManager's shared mode, whereas Fajr's trimmed `packages.txt` intentionally omits `dnsmasq`.
- **Real-hardware installation testing required** — End-to-end verification on bare-metal Arch Linux hardware (including GPU detection and Hyprland session startup) is still in progress.
- **License file pending** — No `LICENSE` file is currently present in this repository (nor in upstream `rizukirr/hyprsimple`). Licensing must be confirmed before a public release.

## 📌 Release Candidate Status

| Component | Status |
|---|---|
| Base Version | `0.5.1` (no Fajr release tag yet) |
| Feature & Refactor Freeze | Frozen for RC |
| Default Stack & Fajr Extras | Implemented |
| Single-Command Installer (`./install.sh`) | Stabilized (bare-metal test in progress) |
| Documentation & Changelog | Updated (RC) |
| Static Analysis (ShellCheck) | Pending |
| Real-Hardware Validation | In Progress |
| Public Release & Tag | Not Published |

## 🙏 Credits

Hyprsimple Fajr is based on [Hyprsimple](https://github.com/rizukirr/hyprsimple) by [rizukirr](https://github.com/rizukirr).

## 📄 License

Pending confirmation. No `LICENSE` file is currently included in this repository (upstream `rizukirr/hyprsimple` also does not include a `LICENSE` file). Please confirm licensing terms before redistributing or tagging a public release.
