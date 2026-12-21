# Changelog

All notable changes in **Hyprsimple Fajr** are documented in this file.

The current codebase is based on upstream [Hyprsimple](https://github.com/rizukirr/hyprsimple) `0.5.1` (`cd7eb0e`). No Fajr release tag has been created yet.

## [0.5.1-rc] — Unreleased (Release Candidate Preparation)

Refactoring and feature work are **frozen** pending validation and real-hardware testing.

### Highlights & Advantages over Base Hyprsimple

- **Streamlined default stack** — Focused default package selection with Ghostty, Zed (`zeditor`), Fileman, Firefox, Fluent icon theme, Starship, and Fastfetch.
- **Minimal AUR footprint** — Trimmed `aur-packages.txt` down to only `wl-screenrec-git`, moving optional tools out of the mandatory install path.
- **Opt-in Fajr Extras** — Added a categorized optional package catalog (`cli`, `dev`, `fonts`, `theme`, `tools`) managed by the `fajr-extras` CLI, keeping the base install lean.
- **Unified single-command installer** — `./install.sh` handles packages, configs, user services, Fileman (clean, with portal), Fluent icons, and optional recommended extras (`btop`, `nwg-look`, HyprMod) in one pass.
- **Modular installer architecture** — Split `install.sh` into a thin orchestrator sourcing dedicated modules under `install/`.
- **Fajr CLI branding** — Introduced `fajr-*` wrapper scripts and shell aliases across bash, zsh, and fish while keeping `hyprsimple-*` scripts as compatible fallbacks.

### Added

- Branded project banner (`assets/banner.png`), updated `README.md`, and `CHANGELOG.md`.
- **Fajr Extras** catalog and helpers:
  - `extras/README.md`
  - `extras/catalog/cli.list`, `dev.list`, `fonts.list`, `theme.list`, `tools.list`
  - `extras/lib/catalog.sh`, `package-manager.sh`, `installer.sh` (Fileman, Fluent, HyprMod)
  - `bin/fajr-extras` CLI
- Modular installer scripts under `install/`:
  - `common.sh`, `preflight.sh`, `packages.sh`, `system.sh`, `releases.sh`, `config.sh`, `nvidia.sh`, `vulkan.sh`, `intel.sh`, `post.sh`.
- Rebranded CLI wrapper scripts in `.local/bin/`:
  - `fajr-update.sh`, `fajr-migrate.sh`, `fajr-debug.sh`, `fajr-plugin`.
- `fajr-*` aliases in `.local/bin/bashrc.sh`, `.local/bin/zsh.sh`, and `.local/bin/fish.fish`.
- Example override updates for `fileman`, `zeditor`, and optional `vars.editor` binding.

### Changed & Fixed (Stabilization Pass)

- Updated `packages.txt` to include Zed, Fileman runtime dependencies, and default CLI utilities; removed Nautilus, Neovim, Yazi, and Papirus from defaults.
- Trimmed `aur-packages.txt` to `wl-screenrec-git`.
- Replaced `yazi` shell function with `fajr-*` / `fajr-extras` aliases in bash, zsh, and fish configurations, pointing `fajr-extras` to `~/.local/share/hyprsimple/bin/fajr-extras`.
- Switched default `fileManager` to Fileman and added `editor = zeditor`.
- Set executable permissions (`+x`) on `bin/fajr-extras` and `.local/bin/fajr-*`, and merged `bin/fajr-post-install` directly into `install/post.sh` so `./install.sh` is the single installer entrypoint with no `permission denied` errors.
- Restored `.config/*`, `.local/bin/*`, `.local/share/*` installation, Hyprland user services (`pipewire`, `hyprpaper`, `hyprpolkitagent`, `hyprsunset`, `battery-monitor`, `hyprsimple-audio-autoswitch`, and bar startup), and migration marker seeding so Hyprland boots with its full Quickshell GUI.
- Deduplicated `follow_latest_release` by sourcing `install/releases.sh` from `install.sh`.
- Restored `set_env_block` in `install/common.sh` and reordered `install.sh` so hardware setup runs after config copy (preventing `~/.config/uwsm/env` from being overwritten).
- Made `install/packages.sh`, `install/nvidia.sh`, `install/vulkan.sh`, and `install/intel.sh` respect `--interactive` vs unattended mode and record package failures cleanly without silent `|| true` swallowing.
- Guarded interactive prompts in `install/post.sh` and `extras/lib/installer.sh` when stdin is not a TTY.
- Updated `bootstrap.sh` repository URL to `khidir0mmku/hyprsimple-fajr` and included `fajr-plugin` in both `bootstrap.sh` and `.local/bin/hyprsimple-update.sh`.
- Removed unused intermediate refactor files (`install/hardware.sh`, `install/hyprland.sh`, `bin/append-to-install.sh`) and redundant `bin/fajr-post-install`.

### Known Issues

- **ShellCheck** has not yet been run (`shellcheck` is not installed in the test environment).
- **Plugin test** requires a test fixture / runtime setup.
- **Hotspot test (`dnsmasq`)** fails because `test/hotspot-removal-test.sh` asserts `dnsmasq` in `packages.txt` for NetworkManager's shared mode, while Fajr's trimmed `packages.txt` omits `dnsmasq`.
- **Real-hardware installation testing** is still required before public release.
- No `LICENSE` file is currently present in the repository (nor in upstream `rizukirr/hyprsimple`).

## [0.5.1] — Upstream Base

- Inherited from `rizukirr/hyprsimple` at commit `cd7eb0e` (`actions/checkout` v7, `0.5.1` release, bar update icon fix).
