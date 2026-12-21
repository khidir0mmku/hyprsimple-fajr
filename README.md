![Hyprsimple Fajr](assets/banner.png)

# Hyprsimple Fajr

**Hyprsimple, reimagined.**

A community-driven fork of Hyprsimple, bringing new features, refinements, and a fresh experience to Arch Linux + Hyprland.

> [!WARNING]
> **Not Ready for Public Use — Unstable**
>
> Hyprsimple Fajr is under active development and **not stable**. Do not install it on a machine you depend on. Features, package lists, and scripts can change or break without notice. Use only for testing.

---

## 🌙 About

Hyprsimple Fajr is an independent community fork of [Hyprsimple](https://github.com/rizukirr/hyprsimple).

Built upon the original foundation, Fajr aims to introduce new ideas, improvements, and a distinct development direction.

## ✨ Goals

- **Performance** — Maintain a lightweight and responsive experience.
- **Customization** — Expand personalization and configuration options.
- **Usability** — Improve everyday desktop workflows.
- **Innovation** — Introduce new features and improvements.
- **Independence** — Follow our own development direction.

## Default applications

- Terminal: Ghostty
- Editor: Zed (`zeditor`)
- File manager: Fileman (installed clean with portal)
- Browser: Firefox
- Icons: Fluent (application icons only; Quickshell/bar icons stay Fajr's own)
- Shell prompt: Starship
- System info: Fastfetch

## Installation (Arch Linux)

**Warning: Unstable. Test only.**

```bash
# Clone the repository
git clone https://github.com/khidir0mmku/hyprsimple-fajr.git
cd hyprsimple-fajr

# Run the main installer (installs default packages)
./install.sh

# After the main install finishes, run the post-install steps
# (Fileman, Fluent icons, optional recommended extras)
./bin/fajr-post-install
```

If you prefer interactive confirmations:

```bash
./install.sh --interactive
./bin/fajr-post-install
```

## Fajr Extras

Optional packages that are **not** installed by default. Install them anytime with:

```bash
fajr-extras list
fajr-extras categories
fajr-extras list cli
fajr-extras install btop
fajr-extras remove btop
```

Recommended extras (btop, nwg-look, HyprMod) are offered by `fajr-post-install`. They remain in the catalog and are skipped if already installed.

See `extras/README.md` for the full catalog.

## 🌐 Website & Documentation

Documentation, project information, and future installation guides will be provided through the official website.

**[Visit Hyprsimple Fajr Website](YOUR_FAJR_WEBSITE_URL)**

## 📌 Development Status

| Component | Status |
|---|---|
| Project Foundation | In Development |
| Branding & Identity | In Development |
| New Features | Planned |
| Documentation | In Development |
| Public Release | Not Available |

## 🙏 Credits

Hyprsimple Fajr is based on [Hyprsimple](https://github.com/rizukirr/hyprsimple).

Original project by [rizukirr](https://github.com/rizukirr).

## 📄 License

MIT License. See [LICENSE](LICENSE) for details.
