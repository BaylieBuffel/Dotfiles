#!/usr/bin/env bash
# Installs the minimal Hyprland + Quickshell setup on a desktop PC (Arch) or Steam Deck (CachyOS).
# Shows a menu to pick the device and modules (modules/*.sh); the choice is remembered, and
# rerunning adds what is newly picked and unlinks what no longer is.
# Existing files are backed up, never deleted. Configs are symlinked back to this repo, so
# editing the files here changes the live config.
set -euo pipefail

DOTS="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
source "$DOTS/installer/lib.sh"

usage() {
    cat <<'EOF'
usage: ./install.sh [options]     without options: pick in the menu
  --device desktop|deck   device (default: last choice, else detected)
  --modules a,b,c         exactly these modules, no menu ("" for none)
  --yes                   last choice (or the device's defaults), no menu
  --dry-run               show what would be installed, change nothing
  --list                  list the modules
  --json                  the same as JSON, with the current choice (for Quickshell's settings menu)
EOF
}

# ---------- modules ----------
declare -A TITLE_OF DESC_OF GROUP_OF DEVICES_OF CONFLICTS_OF PKGS_OF AUR_OF
MODULES=()

load_module() {  # sets TITLE, PKGS, module_install, ... from modules/NAME.sh
    TITLE="" DESC="" GROUP="" DEVICES="" CONFLICTS="" PKGS=() AUR=()
    module_install() { :; }
    module_remove() { :; }
    source "$DOTS/modules/$1.sh"
}

for f in "$DOTS"/modules/*.sh; do
    m="$(basename "$f" .sh)"
    load_module "$m"
    MODULES+=("$m")
    TITLE_OF[$m]="$TITLE" DESC_OF[$m]="$DESC" GROUP_OF[$m]="$GROUP" DEVICES_OF[$m]="$DEVICES"
    CONFLICTS_OF[$m]="$CONFLICTS" PKGS_OF[$m]="${PKGS[*]}" AUR_OF[$m]="${AUR[*]}"
done

contains() { local x="$1"; shift; [[ " $* " == *" $x "* ]]; }
defaults() { local m; for m in "${MODULES[@]}"; do if contains "$1" "${DEVICES_OF[$m]}"; then echo "$m"; fi; done; }

# ---------- choice ----------
SAVED="$CFG/dotfiles/modules.json"
SAVED_DEVICE="" SAVED_MODULES=()
if [[ -f "$SAVED" ]]; then
    mapfile -t lines < <(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["device"], *d["modules"], sep="\n")' "$SAVED")
    SAVED_DEVICE="${lines[0]:-}" SAVED_MODULES=("${lines[@]:1}")
fi

WERE_ON=("${SAVED_MODULES[@]}")
# First run after the separate Desktop-Dotfiles / Deck-Dotfiles repos, which had everything on
if [[ ! -f "$SAVED" && "$(readlink "$CFG/hypr/hyprland.lua" 2>/dev/null)" =~ /(Desktop|Deck)-Dotfiles/ ]]; then
    WERE_ON=("${MODULES[@]}")
fi

DEVICE="" PICK="" PICKED=no YES=no DRY=no JSON=no
while (($#)); do
    case "$1" in
        --device)  DEVICE="${2:-}"; [[ "$DEVICE" == desktop || "$DEVICE" == deck ]] || { usage >&2; exit 2; }; shift ;;
        --modules) [[ $# -ge 2 ]] || { usage >&2; exit 2; }; PICK="$2" PICKED=yes; shift ;;
        --yes)     YES=yes ;;
        --dry-run) DRY=yes ;;
        --list)
            for m in "${MODULES[@]}"; do printf '%-20s %-14s %s\n' "$m" "${DEVICES_OF[$m]}" "${DESC_OF[$m]}"; done
            exit ;;
        --json)    JSON=yes ;;
        -h|--help) usage; exit ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

if [[ -z "$DEVICE" ]]; then
    DEVICE="$SAVED_DEVICE"
    if [[ -z "$DEVICE" ]]; then
        case "$(cat /sys/class/dmi/id/product_name 2>/dev/null)" in
            Jupiter|Galileo) DEVICE=deck ;;   # LCD and OLED Steam Deck
            *) DEVICE=desktop ;;
        esac
    fi
fi
if [[ "$PICKED" == yes ]]; then
    IFS=', ' read -ra SELECTED <<<"$PICK"
elif [[ "$DEVICE" == "$SAVED_DEVICE" ]]; then
    SELECTED=("${SAVED_MODULES[@]}")
else
    mapfile -t SELECTED < <(defaults "$DEVICE")
fi

if [[ "$JSON" == yes ]]; then
    for m in "${MODULES[@]}"; do
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$m" "${GROUP_OF[$m]}" "${TITLE_OF[$m]}" "${DESC_OF[$m]}" \
            "${DEVICES_OF[$m]}" "${CONFLICTS_OF[$m]}"
    done | python3 -c '
import json, sys
modules = []
for line in sys.stdin:
    name, group, title, desc, devices, conflicts = line.rstrip("\n").split("\t")
    modules.append({"name": name, "group": group, "title": title, "desc": desc, "devices": devices.split(),
                    "conflicts": conflicts.split(), "on": name in sys.argv[2:]})
print(json.dumps({"device": sys.argv[1], "modules": modules}))' "$DEVICE" "${SELECTED[@]}"
    exit
fi

if [[ "$PICKED" == no && "$YES" == no ]]; then
    [[ -t 0 && -t 1 ]] || { warn "No terminal for the menu: use --yes or --modules"; exit 2; }
    command -v python3 >/dev/null || sudo pacman -S --needed --noconfirm python
    TMP="$(mktemp -d)"
    trap 'rm -rf "$TMP"' EXIT
    for m in "${MODULES[@]}"; do
        printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$m" "${GROUP_OF[$m]}" "${TITLE_OF[$m]}" "${DESC_OF[$m]}" \
            "${DEVICES_OF[$m]}" "${CONFLICTS_OF[$m]}" "${PKGS_OF[$m]} ${AUR_OF[$m]}"
    done > "$TMP/modules"
    python3 "$DOTS/installer/tui.py" "$TMP/modules" "$TMP/choice" "$DEVICE" "${SELECTED[@]}" \
        || { say "Cancelled, nothing changed"; exit 1; }
    mapfile -t lines < "$TMP/choice"
    DEVICE="${lines[0]}" SELECTED=("${lines[@]:1}")
fi

for m in "${SELECTED[@]}"; do
    contains "$m" "${MODULES[@]}" || { warn "No such module: $m (see --list)"; exit 2; }
    for c in ${CONFLICTS_OF[$m]}; do
        if contains "$c" "${SELECTED[@]}"; then warn "$m and $c can't be used together"; exit 2; fi
    done
done
selected() { contains "$1" "${SELECTED[@]}"; }

# ---------- packages (only the missing ones get installed) ----------
NEED=(kitty brightnessctl playerctl wireplumber upower python
      grim slurp wl-clipboard cliphist ttf-jetbrains-mono-nerd ttf-ibm-plex
      matugen cava bluez bluez-utils python-gobject
      # screenshots (scripts/screenshot)
      libnotify satty jq xdg-user-dirs
      # quick access menu: Wi-Fi, power mode, night light
      networkmanager power-profiles-daemon hyprsunset
      # settings menu: looks for package updates (checkupdates)
      pacman-contrib
      # dark theme for apps
      xdg-desktop-portal-gtk adw-gtk-theme papirus-icon-theme bibata-cursor-theme)
# Quickshell: the repo package, unless the AUR quickshell-git is installed instead
pacman -Qq quickshell-git &>/dev/null || NEED+=(quickshell)
selected theme-kde || NEED+=(hyprpolkitagent)   # theme-kde brings Plasma's agent
NEED_AUR=()
for m in "${SELECTED[@]}"; do
    read -ra p <<<"${PKGS_OF[$m]}"; NEED+=("${p[@]}")
    read -ra p <<<"${AUR_OF[$m]}"; NEED_AUR+=("${p[@]}")
done
missing() { local p; for p in "$@"; do pacman -Qq "$p" &>/dev/null || echo "$p"; done | sort -u; }
mapfile -t MISSING < <(missing "${NEED[@]}")
mapfile -t MISSING_AUR < <(missing "${NEED_AUR[@]}")

say "Device: $DEVICE"
say "Modules: ${SELECTED[*]:-none}"
if [[ "$DRY" == yes ]]; then
    say "Would install: ${MISSING[*]:-nothing}"
    ((${#MISSING_AUR[@]})) && say "Would install from the AUR: ${MISSING_AUR[*]}"
    for m in "${WERE_ON[@]}"; do selected "$m" || say "Would turn off: $m"; done
    exit 0
fi

if ((${#MISSING[@]})); then
    say "Installing: ${MISSING[*]}"
    sudo pacman -S --needed --noconfirm "${MISSING[@]}"
else
    say "All packages already installed"
fi
if ((${#MISSING_AUR[@]})); then
    helper="$(command -v paru || command -v yay)" || { warn "Install paru or yay first, for: ${MISSING_AUR[*]}"; exit 1; }
    say "Installing from the AUR: ${MISSING_AUR[*]}"
    "$helper" -S --needed --noconfirm "${MISSING_AUR[@]}"
fi

# ---------- base ----------
# Services the bar uses: Bluetooth menu/agent and the power mode tile (the Deck's system has its own)
if [[ "$DEVICE" == desktop ]]; then
    for s in bluetooth power-profiles-daemon; do
        if ! systemctl is-enabled -q "$s" 2>/dev/null; then
            sudo systemctl enable --now "$s"
            say "Enabled $s"
        fi
    done
fi

# The choice, read by hypr/modules.lua, shell.qml and wallcolors. Before the links, so a config
# that reloads halfway already sees it.
mkdir -p "$CFG/dotfiles"
{
    printf -- '-- written by install.sh\nreturn { device = "%s", modules = {' "$DEVICE"
    for m in "${SELECTED[@]}"; do printf ' ["%s"] = true,' "$m"; done
    printf ' } }\n'
} > "$CFG/dotfiles/modules.lua"
python3 -c 'import json,sys; print(json.dumps({"device": sys.argv[1], "modules": sys.argv[2:]}, indent=2))' \
    "$DEVICE" "${SELECTED[@]}" > "$SAVED"

# Hyprland config is split into hypr/*.lua. New files first, then drop links to files that are gone
# (modules.lua first and hyprland.lua last, as Hyprland reloads on every change).
link "$DOTS/hypr/modules.lua" "$CFG/hypr/modules.lua"
for f in "$DOTS"/hypr/*.lua; do
    [[ "$f" == */hyprland.lua ]] || link "$f" "$CFG/hypr/$(basename "$f")"
done
link "$DOTS/hypr/hyprland.lua" "$CFG/hypr/hyprland.lua"
for f in "$CFG"/hypr/*.lua; do
    [[ -e "$DOTS/hypr/$(basename "$f")" ]] || unlink_ours "$f"
done
link "$DOTS/quickshell/minimal" "$CFG/quickshell/minimal"
# A shell.qml directly in ~/.config/quickshell makes Quickshell ignore every named config
# (so `qs -c minimal` can't be found): back it up.
if [[ -e "$CFG/quickshell/shell.qml" ]]; then
    mv "$CFG/quickshell/shell.qml" "$CFG/quickshell/shell.qml.bak-$STAMP"
    say "Backed up $CFG/quickshell/shell.qml (it hid the minimal config)"
fi
bin wallcolors btagent screenshot

# Terminal colours from the wallpaper (written by wallcolors)
KITTY_INC='include ~/.local/state/wallcolors/kitty.conf'
if [[ -f "$CFG/kitty/kitty.conf" ]] && ! grep -qxF "$KITTY_INC" "$CFG/kitty/kitty.conf"; then
    printf '\n# wallpaper colours (wallcolors)\n%s\n' "$KITTY_INC" >> "$CFG/kitty/kitty.conf"
    say "Added wallpaper colours to kitty.conf"
fi

# Dark theme for apps. GTK 4/libadwaita and portal-aware apps read the colour-scheme preference
# (gsettings, served by xdg-desktop-portal-gtk); GTK 3 gets adw-gtk3-dark. Both take their colours
# from the wallpaper (gtk/*.css, wallcolors). Qt has its own modules (theme-qt6ct, theme-kde).
gsettings set org.gnome.desktop.interface color-scheme prefer-dark
gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark
gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark
gsettings set org.gnome.desktop.interface cursor-theme Bibata-Modern-Ice
gsettings set org.gnome.desktop.interface cursor-size 24
for v in 3.0 4.0; do
    ini_set "$CFG/gtk-$v/settings.ini" Settings gtk-application-prefer-dark-theme true
    ini_set "$CFG/gtk-$v/settings.ini" Settings gtk-icon-theme-name Papirus-Dark
    ini_set "$CFG/gtk-$v/settings.ini" Settings gtk-cursor-theme-name Bibata-Modern-Ice
    link "$DOTS/gtk/gtk${v%.0}.css" "$CFG/gtk-$v/gtk.css"
    link "$STATE/wallcolors/gtk${v%.0}.css" "$CFG/gtk-$v/wallcolors.css"
done
ini_set "$CFG/gtk-3.0/settings.ini" Settings gtk-theme-name adw-gtk3-dark

# ---------- modules ----------
# Only modules that were on before are turned off, so nothing else is ever touched
for m in "${WERE_ON[@]}"; do
    if ! selected "$m" && contains "$m" "${MODULES[@]}"; then
        say "Turning off: ${TITLE_OF[$m]}"
        load_module "$m"
        module_remove
    fi
done
for m in "${SELECTED[@]}"; do
    say "Module: ${TITLE_OF[$m]}"
    load_module "$m"
    module_install
done

# Remove Caelestia if it's still around
if [[ -d "$CFG/quickshell/caelestia" ]] || systemctl --user cat caelestia-shell.service &>/dev/null; then
    "$DOTS/remove-caelestia.sh"
fi

# Apply now if we're inside Hyprland
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    hyprctl reload >/dev/null && say "Reloaded Hyprland"
    pkill -x qs 2>/dev/null || true
    setsid -f qs -c minimal >/dev/null 2>&1
    say "Started Quickshell"
fi

say "Done. SUPER+Return terminal, SUPER+R launcher, SUPER+Q close, SUPER+A quick access, SUPER+comma settings, SUPER+/ all keybinds. Packages of modules you turned off stay installed; autostart changes apply at the next login."
