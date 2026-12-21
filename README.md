![Hyprsimple Fajr](assets/banner.png)

# Hyprsimple Fajr

**Hyprsimple, reimagined.**

A community-driven fork of Hyprsimple, bringing new features, refinements, and a fresh experience to Arch Linux + Hyprland.

> [!WARNING]
> **Not Ready for Public Use**
>
> Hyprsimple Fajr is currently under development. It is not ready for installation or public use. Features, configurations, and project structure are subject to change.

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

## Fajr Extras

Optional packages that are **not** installed by default. Install them anytime with:

```bash
fajr-extras list
fajr-extras install btop
fajr-extras remove btop
```

Recommended extras (btop, nwg-look, HyprMod) can be offered during install. They remain in the catalog and are detected if already present.

See `extras/README.md` for the full catalog.

## Installation notes

After the main package install, run:

```bash
./bin/fajr-post-install
```

This installs Fileman, Fluent icons, and optionally the recommended extras.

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
