# Dotfiles

Minimal Hyprland + Quickshell setup for my desktop PC (Arch) and Steam Deck (CachyOS).

```bash
./install.sh
```

Pick the device and the modules you want; the device is detected and its usual modules are ticked.
Run it again any time to add or remove modules. Existing files are backed up as `*.bak-<time>`.

| | |
|---|---|
| `./install.sh --yes` | same choice as last time (or the device's defaults), no menu |
| `./install.sh --dry-run` | show what would be installed |
| `./install.sh --list` | list the modules |

Once it runs, SUPER+comma opens the settings (looks, displays, network, modules, updates), SUPER+A the
quick access panel and SUPER+/ all shortcuts.

The configs are linked from this folder, so keep it where it is and edit them here. How it all fits
together is in [CLAUDE.md](CLAUDE.md).
