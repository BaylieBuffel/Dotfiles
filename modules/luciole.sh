TITLE="Luciole file manager"
DESC="Themed file manager on SUPER+E, set as the default for folders."
GROUP="Apps" DEVICES="desktop deck"
PKGS=(luciole)
module_install() {
    link "$DOTS/luciole/config.toml" "$CFG/luciole/config.toml"
    xdg-mime default dev.noctalia.luciole.desktop inode/directory
}
module_remove() { unlink_ours "$CFG/luciole/config.toml"; }
