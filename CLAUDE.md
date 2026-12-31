# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Minimal Hyprland + Quickshell setup for two machines: a desktop PC running Arch and a Steam Deck running CachyOS. It merges the former Desktop-Dotfiles and Deck-Dotfiles repos (both histories are in `git log`). There is no build step and no test suite.

## Devices and modules

`./install.sh` opens a picker (`installer/tui.py`, Python curses) for the device (`desktop` or `deck`, detected from the DMI product name) and the modules. `--yes`, `--device`, `--modules a,b`, `--dry-run`, `--list` and `--json` (for the settings menu) skip it. The choice is saved in `~/.config/dotfiles/` as `modules.json` (read by `shell.qml`, `wallcolors` and the installer) and `modules.lua` (read by `hypr/modules.lua`).

- A module is one file, `modules/NAME.sh`: `TITLE`, `DESC`, `GROUP`, `DEVICES` (where it is on by default), optional `CONFLICTS`, `PKGS`, `AUR`, and the functions `module_install` / `module_remove`. Both must be safe to rerun; `module_remove` runs when a module that was on is unticked, and must only undo what the module made. Helpers (`link`, `unlink_ours`, `bin`, `unbin`, `ini_set`, `source_repo`) are in `installer/lib.sh`. A new `GROUP` also goes in `GROUPS` in `tui.py`.
- Turn features on by module, not by device: `require("modules").has("NAME")` in Lua, `root.has("NAME")` / `theme.has("NAME")` in QML, `"NAME" in MODULES` in `wallcolors`. Helper processes in `shell.qml` use it for `running`, so the other machine never starts them.
- Real hardware differences are in `hypr/device-desktop.lua` and `hypr/device-deck.lua` (monitors, touchscreen, mouse acceleration, blur and shadows; loaded after `looks.lua` and `input.lua`, and before `settings.lua`) and `fastfetch/<device>/`. The Plasma and power button binds in `keys.lua` are Deck only.
- Always on: Hyprland, the bar, screenshots, the GTK dark theme and the packages in `NEED` in `install.sh`.
- `theme-qt6ct` and `theme-kde` exclude each other. The desktop must stay free of KDE Plasma packages, so `theme-kde` is for the Deck, which has Plasma anyway.

## Live config: edit in place

Edit config files in this repo directly, since they are symlinked into the live config. `install.sh` creates the links (backing up anything already there as `*.bak-<timestamp>`, never deleting):

| Repo path | Linked to |
|---|---|
| `hypr/*.lua` (each file separately, both devices') | `~/.config/hypr/` |
| `quickshell/minimal/` (whole dir) | `~/.config/quickshell/minimal` |
| `fastfetch/<device>/` (whole dir) | `~/.config/fastfetch` |
| `fetch/` (whole dir; for the AUR `fetch-git`, which `install.sh` doesn't install) | `~/.config/fetch` |
| `luciole/config.toml` | `~/.config/luciole/config.toml` |
| `fish/config.fish`, `fish/functions/*.fish` (each file separately, by the `fish` module; on by default on the Deck only) | `~/.config/fish/` |
| `gtk/gtk3.css`, `gtk/gtk4.css` | `~/.config/gtk-3.0/gtk.css`, `~/.config/gtk-4.0/gtk.css` |
| `browser/user.js`, `browser/userChrome.css` | the default Firefox/LibreWolf profile (by `browser/setup.sh`) |
| `browser/sidebery.json` | `/usr/lib/mozilla/managed-storage/{3c078156-979c-498b-8990-85f7987dd929}.json` |
| `scripts/wallcolors`, `scripts/btagent`, `scripts/screenshot`, and by their modules `bootart`, `spotifyctl`, `monbright`, `tuflcd`, `steamradial`, `vkeys`, `deckbuttons`, `streamdisplay` | `~/.local/bin/` |

Consequences: a new QML file in `quickshell/minimal/` is live immediately, but a new `hypr/*.lua` file needs `./install.sh --yes` (keeps the current choice), and a new script needs a `bin` line in its module or in `install.sh`. A new runtime dependency belongs in the module's `PKGS`, or `NEED` in `install.sh` if everything needs it.

Exception (only with the repo `quickshell` package; with the AUR `quickshell-git` install.sh skips this and keeps it): `scripts/qs-rebuild` is copied (root-owned) to `/usr/local/bin/qs-rebuild`, because the pacman hook `/etc/pacman.d/hooks/quickshell-rebuild.hook` runs it as root after any `qt6-base` or `quickshell` upgrade. Rerun `./install.sh` after editing it. When the Qt version Quickshell was built against differs from the installed `qt6-base`, it builds Arch's quickshell PKGBUILD (in `~/.local/src/quickshell-pkg`, pkgrel `N.99`) as the user in a background `qs-rebuild` systemd unit, installs it and sends a notification. Logs: `journalctl -u qs-rebuild`; by hand: `qs-rebuild` / `qs-rebuild --check`.

`install.sh` is idempotent and is the full setup: installs missing packages (Quickshell from the repo unless `quickshell-git` is installed), saves the choice, links files (and backs up a top-level `~/.config/quickshell/shell.qml`, which would hide every named config), turns unticked modules off and runs the ticked ones, runs `remove-caelestia.sh` if Caelestia is still present, then reloads Hyprland and restarts Quickshell. It enables the `bluetooth` and `power-profiles-daemon` services on the desktop only. Links into the two old repos are replaced without a backup. Packages of unticked modules stay installed. The SK80 and cooler LCD modules use a working copy in `~/Projects` (`womier-sk80`, `TUF-LCD`) or clone one to `~/.local/src`.

## Applying and checking changes

- Hyprland: `hyprctl reload` (Lua errors show up in `hyprctl` / Hyprland's notification).
- Quickshell: `pkill -x qs; qs -c minimal` (bound to SUPER+SHIFT+R). Run `qs -c minimal` in a terminal to see QML errors and `console.log` output.
- Quickshell IPC, handy for testing popups without keybinds: `qs -c minimal ipc call <target> <fn>`. Targets: `settings` (also `open <section>`), `menu`, `keybinds`, `clipboard`, `wallpaper` (also `set <path>`, `random`, `get`), `bluetooth` (also `power`, `connect <name>`), `media` (`playPause`, `nextTrack`, `previousTrack`), `spotify` (also `resume`), `audio`, `notifications` (also `dnd`, `clearAll`), `brightness` (only `set <percent>`, `get`), `monitors` and `fans` (both `set <percent>`, `get`), `screenshot`, `quick`, `power` (only `button`), `wifi`, `keyboard`, `lcd` (also `start`, `stop`, `layout <dashboard|gauges|clock|music>`). `wifi`, `bluetooth` and `audio` open their section of the settings, `notifications` its tab of the quick access panel. Don't name an IPC function `next` or `previous`: that breaks Quickshell's IPC entirely.
- Theme from a wallpaper by hand: `wallcolors [IMAGE]`.
- Stuck in the `keyrecord` submap (keybinds menu crashed mid-recording): SUPER+SHIFT+Escape.

## Hyprland config is Lua, not hyprlang

`hypr/hyprland.lua` only `require`s the section files (`env`, `autostart`, `looks`, `input`, `device-<device>`, `settings`, `keys`, `rules`, `stream`). Everything uses Hyprland's Lua API (`hl.config`, `hl.bind`, `hl.dsp.*`, `hl.window_rule`, `hl.on("hyprland.start", …)`), with type stubs from `/usr/share/hypr/stubs` (see `hypr/.luarc.json`). `programs.lua` is a shared module returning program names, required by `keys.lua`.

In `keys.lua`, every bind goes through the local `bind(keys, description, dispatcher, opts)` helper and needs a unique description: the keybinds menu (SUPER+/, and Shortcuts in the settings; both are `KeybindsEditor.qml`) lists binds by description from `hyprctl binds -j`. Its changes live in `~/.local/state/keybinds/overrides.lua`, which `keys.lua` reads: `keys[description] = { keys, cmd, off }` changes, replaces (with a shell command) or turns off a built-in bind, and `custom = { { desc, keys, cmd } }` are binds added in the menu. `overrides.json` is the menu's own copy, with each bind's default keys. Renaming a description orphans its override. While recording keys the menu switches Hyprland to the empty `keyrecord` submap so keys reach it instead of running binds.

Monitors are in `device-*.lua`: the desktop pins DP-5 and DP-6 (`hyprctl monitors` lists names), anything else gets its preferred mode. The Deck's built-in panel `eDP-1` is portrait and rotated with `transform = 3`; its touchscreen uses the same transform. Blur and shadows are on for the desktop and off on the Deck to save battery. Check either device without installing it by pointing `HOME` at a folder with `.config/hypr` and `.config/dotfiles/modules.lua` and running `Hyprland --verify-config -c`.

## Steam Input on the desktop

The `steam-input` module (both devices) is for the Steam Controller on the PC and the Deck's own controls. With the desktop layout Steam moves the mouse through XTest, which only reaches Xwayland: its cursor is invisible, but clicks still land in X11 windows. extest (AUR `extest`, the 64-bit one) turns that into a uinput device, `extest fake device` in `hyprctl devices`, once Steam sends its first input. It has to be preloaded when Steam starts, by `autostart.lua` and the generated `~/.local/share/applications/steam.desktop`; `steam` typed in a terminal doesn't have it. extest measures the largest display once, at the first input, but only for absolute positions (a layout's mouse regions); trackpads move relatively, so the headless display for streams doesn't affect them.

## Streams on a headless display

The `moondeck` module (off by default) makes Sunshine run `scripts/streamdisplay start|stop` around its `MoonDeckStream` and `Desktop` apps (`prep-cmd` in `~/.config/sunshine/apps.json`) and capture the display `MOONDECK` (`output_name` in `sunshine.conf`). `Desktop` also gets the command `streamdisplay hold`, which removes the display 20 s after the client is gone (seen by Sunshine's UDP video port closing), because an app without a command keeps running after a disconnect. Sunshine's other apps don't add the display and fall back to a real one. `start` adds a headless output in the client's resolution to the right of the others and focuses it; `stop` removes it and moves its windows back. It never changes the real monitors, and always exits with 0, because Sunshine cancels the stream when a prep command fails. `hypr/stream.lua` keeps the mode across config reloads (from `$XDG_RUNTIME_DIR/streamdisplay.lua`) and moves windows started by Steam (`SteamGameId` in their environment) there when something else had focus. The settings menu leaves `MOONDECK` out of the displays, or it would be saved in the arrangement. Stuck display: `streamdisplay stop`. Test without a client: `SUNSHINE_CLIENT_WIDTH=1280 SUNSHINE_CLIENT_HEIGHT=800 SUNSHINE_CLIENT_FPS=60 streamdisplay start --no-focus`.

## Wallpaper-driven theming (spans several files)

1. Quickshell (`shell.qml`) draws the wallpaper itself (`Wallpaper.qml`, Background layer; no hyprpaper/swww), with the background audio visualizer on top of it. Images come from `$QS_WALLPAPER_DIR` or `~/Pictures/Wallpapers`; the choice is saved in `~/.local/state/quickshell-minimal/wallpaper` and restored at startup.
2. On every wallpaper change (and at startup) `shell.qml` runs `~/.local/bin/wallcolors <path>` detached.
3. `wallcolors` (Python) gets a Material You palette from `matugen` and writes to `~/.local/state/wallcolors/`:
   - `colors.json` is watched live by `shell.qml` (`FileView`) and becomes the shell theme (`sheet`, `row`, `rowHover`, `text`, `soft`, `accent`, `alarm`, `alarmText`; the older `bg`, `fg`, `surface`… are for `tuflcd` and `screenshot`);
   - `kitty.conf` is included from the user's kitty.conf, and kitty is reloaded with SIGUSR1;
   - `hypr.lua` is `dofile`d by `hypr/looks.lua` for border colours, then `hyprctl reload`;
   - the accent is also sent via OpenRGB to the mouse and to the case fans (all on the MSI board's Mystic Light ARGB headers, set to Static; device names in `WALLCOLORS_MOUSE` / `WALLCOLORS_FANS`), and to the SK80 keyboard via `sk80ctl`. The ASUS TUF LC III cooler isn't supported by OpenRGB; its LCD gets the colours through `tuflcd theme` if its menu is set to follow the wallpaper.
   - app themes: `gtk3.css`/`gtk4.css` (imported by `gtk/*.css`, read when an app starts), `firefox.css` and `userContent.css` (read when the browser starts), and outside that folder `~/.config/qt6ct/wallcolors.conf` and `~/.config/luciole/colors.toml` (both picked up live).
   It holds a file lock so rapid wallpaper changes queue up, and only rewrites files whose content changed.
4. Every consumer has a Catppuccin Mocha fallback for when the generated files don't exist yet; keep those fallbacks when changing colour handling.

## Login screen (SDDM)

The `login-screen` module (desktop only; it does nothing on the Deck, whose own SDDM setup starts Game Mode) copies `sddm/minimal/` to `/usr/share/sddm/themes/minimal`, root-owned because it handles the password: rerun `./install.sh --yes` after editing it. It writes `/etc/sddm.conf.d/10-dotfiles.conf` and enables `sddm` for the next boot, unless another login manager is on; it never starts or restarts it. SDDM's user can't read the home folder, so `wallcolors` puts a copy of the wallpaper and a `theme.conf` (colours, corners, transparency, blur, 12-hour clock) in `/var/lib/dotfiles-login`, which belongs to the user; the theme's `theme.conf.user` links to it. `wallcolors --login` updates only that; `shell.qml` runs it when the look changes in the settings.

`Main.qml` runs without Quickshell or Hyprland, so it repeats the names from `shell.qml` (`theme.surface`, `corner`…), `MenuRow` and `PowerButtons`, and blurs the wallpaper itself: keep it looking like them. Preview it without logging out: `sddm-greeter-qt6 --test-mode --theme ~/Dotfiles/sddm/minimal` (fallback colours; with the installed path, the wallpaper's). A QML error makes SDDM show its built-in theme. If it doesn't come up at all: Ctrl+Alt+F3, log in, `sudo systemctl disable sddm`.

## Boot menu, boot and shutdown screen (Limine, Plymouth)

The `boot-screen` module (desktop only) has two halves. `scripts/bootart` (Python, Pillow; run by `wallcolors`, as the user) draws all pictures into `/var/lib/dotfiles-boot`, text included, in the sizes and names of `sddm/minimal/Main.qml`: keep them looking alike. When its `ready` file changes, `dotfiles-boot.path` starts `boot/dotfiles-boot update` as root, which only checks and copies them. That script, the units and `boot/plymouth/` are copied, root-owned: rerun `./install.sh --yes` after editing them.

A mistake here can keep the PC from starting, so:
- The normal initramfs and its menu entry stay as they were (plus `plymouth.enable=0`, and "no boot screen" in its name). The boot screen's entry uses its own `/boot/initramfs-linux-splash.img`, built by a second preset in `/etc/mkinitcpio.d/linux.preset` with `-A plymouth`, so kernel updates rebuild both.
- The pictures are in a second, tiny initramfs (`/boot/dotfiles-splash.img`) that overwrites those in the first, so a new wallpaper never rebuilds an initramfs.
- In `/boot/EFI/arch-limine/limine.conf` only the parts between `# dotfiles:` marks are ours. The original is next to it as `limine.conf.before-dotfiles`, and in `/boot/limine.conf`, which Limine reads when the real one is missing. `dotfiles-boot remove` undoes everything.
- `mkinitcpio` exits with an error here even when all is well (no `fsck.btrfs`), so `dotfiles-boot` looks into the image instead. `/boot` is FAT: `chmod` fails there.

`minimal.script` only moves the border between an empty and a filled picture of the row: by the length of the last boot when starting, and slowly emptying when shutting down (nothing tells how long that takes). Plymouth uses the firmware's framebuffer (`UseSimpledrm`) until the NVIDIA driver loads, late in the boot. Test changes in a virtual machine (QEMU with OVMF), never by rebooting first. If the boot screen doesn't come up: pick the second entry, then untick the module.

## Look of the shell

- The bar and its menus are one flat field (`theme.bg`: Material `on_primary`) with rows (`theme.surface`: `primary_container`) on it. Menus hang from the bar: no gap, no border (`Sheet.qml`). `theme.accent` as a fill only means on, a level, or selected.
- Everything with a value (volume, brightness, song position, memory, battery) is a field that fills from the left, with its text inverted on the filled part (`Fill.qml`, with the content given once as `face`).
- Text is IBM Plex Sans Condensed (`theme.font`), icons are from the Nerd Font (`theme.icons`, use `Glyph.qml`).
- Corners are square unless rounded in the settings. Never write a radius in the QML files: use `theme.corner` (rows), `theme.radius` (menus), `theme.inset` (rows' distance to the menu's edge) and `theme.gap` (between rows). `radius: 0` on the bar's cells is on purpose. `border-radius: 0` in `gtk/*.css` and `browser/*.css` and `corner_radius_scale = 0.0` in `luciole/config.toml` stay square. Exception: `RadialMenu.qml` is a wheel. (Qt's Fusion style draws its own slight rounding, which qt6ct can't turn off; Breeze rounds its own corners too.)
- `theme.bg` is always opaque, also as the text colour on the accent; `theme.sheet`, `theme.barSheet`, `theme.surface` have the transparency from the settings in them. A window that can become see-through needs `surfaceFormat.opaque: false` if its own `color` changes.

Menu rows are `MenuRow` (base), `SwitchRow`, `LevelRow` and `ChoiceRow`, inside a `RowView`, which scrolls and moves the D-pad/arrow selection (`current`) to the nearest row. Outside a `RowView` their `menu` can be any object with `theme` and `current` (see `MediaPanel.qml`).

## Settings menu

`SettingsMenu.qml` (SUPER+comma; full screen on the Deck) only draws, with one section drawn by `SectionPage.qml`. What is in it is data in `SettingsModel.qml`: sections with rows (`level`, `toggle`, `choice`, `list`, `action`, `head`), so that its own search and the start menu's can go through them. Add a setting there; sections that need lists of their own have a `page` file (`NetworkPage`, `BluetoothPage`, `SoundPage`, `DisplaysPage`, `LookPage`, `CoolerPage`); they also have to fit the 480 px wide quick access panel. Connecting to a network or pairing continues in `Connector.qml` when the menu is closed.

`Settings.qml` stores changes in `~/.config/dotfiles/settings.json` (only what differs from its `defaults`, so changing a default in the repo still works for untouched settings; the Hyprland ones there must match the `hypr/*.lua` files). Read with `theme.settings.get(key)`. The keys in `forHyprland` and `monitors` are also written to `settings.lua`, applied by `hypr/settings.lua`, followed by `hyprctl reload`. `wallcolors` reads `scheme`, `mouseLight` and `keyboardLight` from the JSON.

- Blur is Hyprland's: `hypr/settings.lua` adds a layer rule for the bar and the menus once either is transparent. A new menu's namespace must be added to it.
- Display changes are only in `settings.lua` (`trial`) until they are kept, and go back after 15 s; `DisplaysPage` moves monitors by dragging, the Position row does it without a mouse. `displays.js` keeps them against each other without gaps (the mouse can't cross those), also when their size changes. `hyprctl` rounds scales to 2 decimals, so use `scaleOf`. A new resolution also needs a scale that fits it (`tryResolution`).
- Modules: read with `install.sh --json`, applied by running `install.sh --modules` in kitty. Updates: `git fetch` in the repo, `checkupdates` (pacman-contrib) and `qs-rebuild --check`; updating runs in kitty too.
- Turning the screen off and sleeping when idle: two `IdleMonitor`s in `shell.qml`, off by default (no hypridle).
- The Deck's power button bind calls `power button`, which sleeps, shuts down or opens the quick access panel; it falls back to `systemctl suspend` when Quickshell isn't running.

## Dark theme for apps

`install.sh` sets the freedesktop colour-scheme to `prefer-dark` (gsettings, served to apps by `xdg-desktop-portal-gtk`), GTK 3 to `adw-gtk3-dark`, icons to Papirus-Dark, the cursor to Bibata-Modern-Ice. The `theme-qt6ct` module sets Qt to qt6ct (`QT_QPA_PLATFORMTHEME=qt6ct` in `env.lua`) with Fusion and the wallpaper palette `~/.config/qt6ct/wallcolors.conf`. That palette lists one colour per `QPalette` role in Qt's order (22). An existing `qt6ct.conf` only has its stock `darker` palette and unset icon theme replaced. `autostart.lua` imports the Qt theme into the systemd user env and restarts the portal. Check with `gdbus call --session -d org.freedesktop.portal.Desktop -o /org/freedesktop/portal/desktop -m org.freedesktop.portal.Settings.ReadOne org.freedesktop.appearance color-scheme` (1 = dark). The polkit agent is `hyprpolkitagent` (a systemd user unit), or Plasma's with `theme-kde`; `autostart.lua` starts it.

The `theme-kde` module uses KDE's platform theme (`QT_QPA_PLATFORMTHEME=kde`) instead, which takes colours from `~/.config/kdeglobals` (Breeze Dark only if no colour scheme is set there), so Qt apps do not follow the wallpaper. Plasma's GTK settings sync can rewrite `~/.config/gtk-*/` in a Plasma session; rerun `./install.sh --yes` and check `git diff gtk/` if GTK apps lose their colours. Gotcha: Steam's Game Mode session leaves `XDG_DESKTOP_PORTAL_DIR=""` in the systemd user env, which hides every portal backend; `autostart.lua` unsets it.

## File manager

Luciole (`programs.lua`, SUPER+E's `files`; from noctalia-dev, not the font of that name). `luciole/config.toml` is the base; its Settings window saves to `~/.config/luciole/settings.toml`, which wins and isn't in the repo. Check edits with `luciole config validate luciole/config.toml`.

## Browser (Firefox / LibreWolf)

Tabs are in the Sidebery extension's sidebar and the top tab strip is hidden. `browser/setup.sh` (run by the `browser-theme` module; rerun it after creating a profile) links the files into each browser's default profile, but only once Sidebery is installed there (otherwise no tabs would be visible). All changes need a browser restart.
- `userChrome.css`: the browser window. It `@import`s `wallcolors.css` (the generated `firefox.css`).
- `userContent.css`: Sidebery's look (its `--s-*` and `--tabs-*` variables) and the new tab page. `@import` doesn't work in this file, so the profile links to the copy `wallcolors` writes with the colours on top: run `wallcolors` after editing it.
- `sidebery.json`: Sidebery's settings, read through `storage.managed`. They win over its own settings page, so change them here; settings not listed stay editable there. Don't put it in `~/.librewolf` or `~/.mozilla`: creating those can make the browser look for its profiles there.
- `user.js` reopens Sidebery at each start through `sidebar.backupState`. If the sidebar is closed there are no tabs in sight: Ctrl+E (Sidebery's default) toggles it.

## Default editor

nvim, set in three places: `EDITOR`/`VISUAL` in `hypr/env.lua` (imported into the systemd user env by `autostart.lua`), fish universal variables (set by `install.sh`, for shells outside Hyprland), and a `/usr/local/bin/vi` link to nvim for programs that run `vi` directly.

## Quickshell structure

`shell.qml` is the `ShellRoot` and owns all shared state: the palette, wallpaper, the active MPRIS player, and a single `popup`/`popupScreen` pair (only one popup is open at a time). Per screen (`Variants` over `Quickshell.screens`) it creates the bar (`Bar.qml`) plus each popup component (`StartMenu`, `WallpaperPicker`, `ClipboardMenu`, `KeybindsMenu`, `TrayMenu`, `MediaPanel`, `SpotifyMenu`, `ScreenshotMenu`, `QuickPanel`, `SettingsMenu`, `LcdMenu`). Each popup is a `PanelWindow` that receives `theme: root` (colours, font, helpers like `fileUrl`) and `bar`, uses `HyprlandFocusGrab` to close on outside clicks, and emits `closeRequested()` instead of changing state itself. Follow that pattern for new popups and add an `IpcHandler` in `shell.qml` if it needs a keybind.

A button in one menu must not open another menu somewhere else on the screen (exceptions: the Settings row in the quick access panel, settings found by the start menu, and `SpotifyMenu`, which takes `MediaPanel`'s place under the song). Show it inside the menu it is in instead: put the contents in a file of their own, and let a popup with a keybind or IPC target be a thin window around the same file. `KeybindsEditor` is in `KeybindsMenu` and the settings, `CoolerPage` in `LcdMenu`, the settings and the panel, `SpotifyPicker` in `SpotifyMenu` and the panel, `LookPage` (wallpapers) in the settings and the panel. In `QuickPanel` that is `open(name)`, which sets `theme.panelPage` to a section of the settings (drawn by `SectionPage`), `cooler`, `wallpaper` or `spotify`; Escape/B or the header goes back.

Helper processes started by `shell.qml`:
- `btagent` (Python, python-gobject): BlueZ "NoInputNoOutput" default pairing agent, since Quickshell can start pairings but can't answer them. Restarted after 5 s if it exits, and dies with its parent via `PR_SET_PDEATHSIG`. It only authorises services for trusted devices; `BluetoothPage` marks a device trusted before pairing.
- `cava -p cava-bg.conf` (stereo, 64 bars = 32 per channel, 60 fps), only while music plays (and unless turned off in the settings), feeding `BackgroundVisualizer.qml`: drawn inside `Wallpaper.qml` on top of the image (so behind every window), flush with the bottom and side edges, 30% of the screen tall, in the accent colour at 55% opacity, fading in and out with playback. Left half = left channel, right half = right channel; cava puts the bass in the centre, so `level()` reverses each half to put the bass at the screen edges and the highs in the middle.
- `steamradial` (Python, python-websockets): Steam only draws Steam Input radial menus inside games and Big Picture, so with the desktop layout they work but are invisible. This hooks the menu class in Steam's UI through its local debugging port (127.0.0.1:8080, opened by `-cef-enable-debugging` in the same places that preload extest, or by Decky Loader's `~/.steam/steam/.cef-enable-remote-debugging`, which is gone after a start with Millennium; the script waits until `steamwebhelper` runs with the port) and prints the menu state as JSON lines; `RadialMenu.qml` draws it, click-through. It only reports, Steam still handles the input. A Steam update can break it (look for `steamradial: attached to Steam` in the `qs -c minimal` output); touch menus and hotbars aren't drawn. It also takes over Steam's desktop keyboard: it hides the keyboard window Steam asks its UI for (Steam+X) and reports `{"keyboard": true}`, which toggles `OnScreenKeyboard` (`steamradial: took over Steam's keyboard` in the output). With `--no-keyboard` (passed when the `keyboard` module is off) it leaves Steam's alone. With `--no-steam-focus` (passed when `deck-menu` is on) it turns off Steam's "Guide button focuses Steam", which Steam's settings hide on the Deck, so the Steam button only opens `StartMenu` (`steamradial: Steam button no longer opens Steam` in the output), and turns it on again when it stops. Steam's own keyboard comes back when the script stops; games and Big Picture keep theirs.
- `vkeys` (Python, python-evdev): the virtual keyboard device (`/dev/uinput`) the on-screen keyboard types with; takes `1 KEY_A`, `0 KEY_A` and `reset` lines on stdin.
- `deckbuttons` (Python): prints `quick`, `steam`, `l1` and `r1` when the "..." button, Steam button and bumpers of the Deck or a 2026 Steam Controller (a class each with their report layout) are pressed, read from the hidraw reports (every 5 s it looks for new controllers; Steam doesn't pass "..." and the Steam button to the desktop). It only listens. `steam` toggles `StartMenu` and is only printed for a short tap on its own, on release, so Steam+X and other shortcuts don't trigger it. `quick` is printed on release too, because holding "..." and pushing the left stick up or down prints `brighter` / `dimmer` instead (repeated, also in games; `stepBrightness` in `shell.qml`, the monitors on the desktop). `quick` and `steam` are left out while Big Picture or a game started by Steam has focus, since Steam opens its own menus there. `connected` / `disconnected` follow whether a Steam Controller is on (it reports all the time, its Puck is always there); button hints in the menus show with `theme.buttonHints`, always on the Deck. `battery N [charging]` is the Steam Controller's battery (hidraw report 0x43), for the bar; other controllers' come from UPower.
- `cliphist` for `ClipboardMenu` (Hyprland's autostart runs `wl-paste --watch cliphist store`).

On-screen keyboard (`OnScreenKeyboard.qml`; Steam+X, SUPER+K, quick access tile): not one of the popups but its own `keyboardScreen` state, so it can stay open while typing in them. It never takes focus and reserves its height, so windows move up. Every popup's `HyprlandFocusGrab` must list `bar.keyboard`, or tapping a key closes the popup, and tall popups limit their height with `theme.popupRoom(screen)`. Labels are for the US layout. Modifiers are only sent around the keys they apply to, because a held Super would turn a trackpad click on a key into the "Drag window" bind.

Notifications: `shell.qml` holds the `NotificationServer`, so Quickshell is the desktop's notification daemon (don't install mako/dunst). Every notification stays in `trackedNotifications` as the history until dismissed or closed by its app (max 100, lost when Quickshell restarts); `toastIds` are the ones also shown as popups by `NotificationPopups`. Both views draw `NotificationCard`. Do not disturb only lets urgent ones pop up and is saved in `~/.local/state/quickshell-minimal/dnd`. `expireTimeout` is in milliseconds, although Quickshell's docs say seconds.

Volume and brightness popup (`LevelPopup.qml`): not one of the popups but its own `levelScreen` state in `shell.qml`. It reacts to the values (`volume`, `volumeMuted`, `brightness`), not to the keys, so any program's change shows it; `showLevel` skips it while a menu with that slider is open. The first second after the default output changes is ignored, because the volume is still loading then. At 0% or 100% another key press changes nothing, so it doesn't show.

Monitor brightness: `scripts/monbright get|set N` runs ddcutil (DDC/CI, VCP 0x10) on every external monitor; each monitor's I2C bus and maximum are cached in `$XDG_RUNTIME_DIR/monbright-buses` (delete it after plugging in a monitor), so a change is one `setvcp` per monitor, with `--skip-ddc-checks` once the monitor is cached (~0.25 s instead of ~1.2 s). Its level is hidden when no monitor answers. Fan brightness: `wallcolors --fan-brightness [N]` saves N in `~/.local/state/wallcolors/fan-brightness` and recolours only the fans with the LED colour scaled to N% (works in any board mode; full wallpaper runs keep it); tapping the fan icon toggles 0/100. Both setters in `shell.qml` queue only the latest value while a call is running. `autostart.lua` starts `openrgb --server`; every `openrgb` call in `wallcolors` goes through it (~25 ms; without it each call re-detects devices for ~1.5 s, but still works). Don't add `--noautoconnect` back.

Backlight brightness: percentages use brightnessctl's `-e4` curve in both `shell.qml` and `keys.lua`; keep them the same. The level in `QuickPanel` follows the sysfs file, so key presses show up too.

Quick access panel (`QuickPanel`; SUPER+A, its bar button, the Deck's "..." button): the same on both machines, along the right edge, with tabs for notifications (also the bell and SUPER+N), quick settings, performance and music. `theme.panelTab` is the tab. It is moved through with keys, which the Steam desktop layout sends for the D-pad (arrows), A (Return) and B (Escape); L1/R1 come from `deckbuttons` (`panelStep`). Rows and tiles for hardware only show with their module. The power buttons (`PowerButtons`, also in `StartMenu`) ask for a second tap, all but Sleep. Night light is `hyprsunset`, run by `shell.qml`; its tile only shows when that is installed. TDP, GPU clock and CPU boost go through `steamosctl` (no root needed) and are hidden when SteamOS Manager isn't running. Don't name a QML property `on` + capital letter: QML takes it for a signal handler.

Wi-Fi (`NetworkPage`; Quickshell.Networking on NetworkManager) scans only while open; a new network that fails to connect is forgotten again, because NetworkManager saves it before trying. WPA/WPA2/WPA3 passwords and open networks only, no enterprise or hidden ones.

Spotify: the song on the bar opens `MediaPanel`, and `SpotifyMenu` (recently played, playlists, search) with a right click, from that panel, or when nothing plays. `SpotifyPicker` and the music tab of `QuickPanel` also show and control what plays on any device of the account (phone, desktop), through the shared `SpotifyRemote` (`theme.spotify`), which polls `spotifyctl player` while either is open; picked songs play on the highlighted device chip (the one playing now, else this one), and picking another device moves playing music there. All of it runs `scripts/spotifyctl` (Web API, PKCE login with the user's own client ID, saved in `~/.local/state/spotifyctl/auth.json`; never commit it), where the device `local` is the local `spotifyd`, found by its device name. Logins last about 180 days; the menu then shows its setup page again. Songs are played inside their playlist or album so music continues after them.

Cooler LCD: `CoolerPage` (in the settings under Lights and cooler, behind the panel's Cooler LCD arrow, and in `LcdMenu`) edits the TUF-LCD repo's `tuf_config.json` through `scripts/tuflcd`, the same file its `config_gui.py` uses. `shell.qml` holds the state (`lcd`, the last `tuflcd status`) and batches changes (`lcdSet`); every tuflcd command except `preview`, `pick`, `gui` and `theme` prints the new status. `tuf_lcd` runs as the systemd user unit `tuf-lcd` (logs: `journalctl --user -u tuf-lcd`) and reloads the config when the file changes, so only on/off restarts it. Drawing, layouts and media fitting live in TUF-LCD's `tuf_lcd.py`; `tuflcd preview` imports it, so the preview always matches. "Colours from the wallpaper" and "Start at login" (`tuflcd login` in `autostart.lua`) are saved in `~/.local/state/tuflcd/options.json`.

Screenshots: `scripts/screenshot region|window|screen [DELAY]` (grim, slurp) saves to `~/Pictures/Screenshots`, copies, and sends a notification whose buttons it waits for (Edit opens satty). `ScreenshotMenu` and the buttons in `QuickPanel` just run it (the panel's wait 0.7 s, for its own fade-out). The layer rule in `hypr/rules.lua` turns off fade-outs that would otherwise end up in the picture.

`StartMenu` also finds settings; it sorts apps by launch count, stored via `Quickshell.statePath("app-usage.json")`. App icons use the `QS_ICON_THEME` env var set in `hypr/env.lua`.
