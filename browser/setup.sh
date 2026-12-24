#!/usr/bin/env bash
# Links user.js, userChrome.css and userContent.css (the copy wallcolors makes) into the profile each installed Firefox /
# LibreWolf starts with. Run by install.sh; run it again after creating a profile. Profiles without
# the Sidebery extension are skipped: the theme hides the tab strip, so they'd show no tabs at all.
# --remove unlinks them again.
set -euo pipefail

DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
DOTS="$(dirname "$DIR")"
source "$DOTS/installer/lib.sh"

# The profile(s) a browser opens by default: [Install...] sections, else the one marked Default=1
default_profiles() {
    python3 - "$1" <<'PY'
import configparser, os, sys
root = sys.argv[1]
c = configparser.ConfigParser(interpolation=None, strict=False)
c.read(os.path.join(root, "profiles.ini"))
found = [c[s]["Default"] for s in c.sections() if s.startswith("Install") and "Default" in c[s]]
if not found:
    found = [c[s]["Path"] for s in c.sections() if s.startswith("Profile") and c[s].get("Default") == "1"]
for p in dict.fromkeys(found):
    path = os.path.join(root, p)
    if os.path.isdir(path):
        print(path)
PY
}

# wallcolors writes these with the wallpaper's colours; until it has run, use the fallback colours
mkdir -p "$STATE/wallcolors"
[[ -f "$STATE/wallcolors/userContent.css" ]] || cp "$DIR/userContent.css" "$STATE/wallcolors/userContent.css"

n=0 skipped=0
for root in "$CFG/librewolf/librewolf" "$HOME/.librewolf" "$CFG/mozilla/firefox" "$HOME/.mozilla/firefox"; do
    [[ -f "$root/profiles.ini" ]] || continue
    while IFS= read -r profile; do
        if [[ "${1:-}" == --remove ]]; then
            # the last two link to wallcolors' output, not into the repo
            for f in chrome/userContent.css chrome/wallcolors.css; do
                if [[ "$(readlink "$profile/$f")" == "$STATE"/wallcolors/* ]]; then rm "$profile/$f"; fi
            done
            unlink_ours "$profile/user.js" "$profile/chrome/userChrome.css"
            continue
        fi
        if [[ ! -f "$profile/extensions/{3c078156-979c-498b-8990-85f7987dd929}.xpi" ]]; then
            say "Skipped $(basename "$profile"): install Sidebery from https://addons.mozilla.org/firefox/addon/sidebery/, then run $DIR/setup.sh"
            skipped=1
            continue
        fi
        n=$((n + 1))
        link "$DIR/user.js"         "$profile/user.js"
        link "$DIR/userChrome.css"  "$profile/chrome/userChrome.css"
        link "$STATE/wallcolors/userContent.css" "$profile/chrome/userContent.css"
        link "$STATE/wallcolors/firefox.css" "$profile/chrome/wallcolors.css"
    done < <(default_profiles "$root")
done
if [[ "${1:-}" == --remove ]]; then
    say "Browser theme removed; restart the browser"
elif ((n)); then
    say "Browser theme linked ($n profile(s)); restart the browser to load it"
elif ((!skipped)); then
    say "No Firefox/LibreWolf profile yet: start the browser once, then run $DIR/setup.sh"
fi
