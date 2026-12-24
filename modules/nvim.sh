TITLE="Neovim as default editor"
DESC="Sets EDITOR and VISUAL in Hyprland and fish, and links vi to nvim."
GROUP="Apps" DEVICES="desktop deck"
PKGS=(neovim)
# hypr/env.lua sets EDITOR/VISUAL for the Hyprland session; the fish universal variables cover
# shells started outside it (SSH, TTY, other desktops). Programs that ignore both run "vi", which
# Arch's vim package doesn't provide, so point that at nvim too.
module_install() {
    if command -v fish &>/dev/null; then
        fish -c 'set -Ux EDITOR /usr/bin/nvim; set -Ux VISUAL /usr/bin/nvim'
    fi
    if ! command -v vi &>/dev/null; then
        sudo ln -s /usr/bin/nvim /usr/local/bin/vi
        say "Linked vi to nvim"
    fi
}
module_remove() {
    if command -v fish &>/dev/null; then
        fish -c 'for v in EDITOR VISUAL; test "$$v" = /usr/bin/nvim; and set -Ue $v; end; true'
    fi
    if [[ "$(readlink /usr/local/bin/vi 2>/dev/null)" == /usr/bin/nvim ]]; then sudo rm /usr/local/bin/vi; fi
}
