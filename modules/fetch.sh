TITLE="Fastfetch and fetch"
DESC="Boxed system info. Also links the config for fetch-git (AUR, not installed here)."
GROUP="Apps" DEVICES="desktop deck"
PKGS=(fastfetch)
module_install() {
    # one folder per device: the desktop hides its integrated GPU, the Deck has only that
    link "$DOTS/fastfetch/$DEVICE" "$CFG/fastfetch"
    link "$DOTS/fetch" "$CFG/fetch"
}
module_remove() { unlink_ours "$CFG/fastfetch" "$CFG/fetch"; }
