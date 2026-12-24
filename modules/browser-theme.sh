TITLE="Browser theme"
DESC="Firefox/LibreWolf: vertical Sidebery tabs and wallpaper colours. Needs the Sidebery extension."
GROUP="Apps" DEVICES="desktop deck"

# Sidebery reads its settings from the managed-storage file, which both browsers look for in
# /usr/lib/mozilla. (Not in ~/.librewolf or ~/.mozilla: creating those can make the browser look
# for its profiles there.)
SIDEBERY="/usr/lib/mozilla/managed-storage/{3c078156-979c-498b-8990-85f7987dd929}.json"
module_install() {
    if [[ "$(readlink "$SIDEBERY" 2>/dev/null)" != "$DOTS/browser/sidebery.json" ]]; then
        sudo mkdir -p "$(dirname "$SIDEBERY")"
        sudo ln -sfn "$DOTS/browser/sidebery.json" "$SIDEBERY"
        say "Linked the Sidebery settings"
    fi
    "$DOTS/browser/setup.sh"
}
module_remove() {
    "$DOTS/browser/setup.sh" --remove
    if ours "$SIDEBERY"; then sudo rm "$SIDEBERY"; say "Unlinked the Sidebery settings"; fi
}
