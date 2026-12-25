TITLE="Fish shell"
DESC="Fish config: git abbreviations, colours, Starship prompt and a fastfetch greeting."
GROUP="Apps" DEVICES="deck"
PKGS=(fish starship eza)
# Each file separately: fish writes its own state (fish_variables) and saved functions next to them.
# Doesn't change the login shell.
module_install() {
    local f
    link "$DOTS/fish/config.fish" "$CFG/fish/config.fish"
    for f in "$DOTS"/fish/functions/*.fish; do link "$f" "$CFG/fish/functions/$(basename "$f")"; done
}
module_remove() {
    local f
    unlink_ours "$CFG/fish/config.fish"
    for f in "$DOTS"/fish/functions/*.fish; do unlink_ours "$CFG/fish/functions/$(basename "$f")"; done
}
