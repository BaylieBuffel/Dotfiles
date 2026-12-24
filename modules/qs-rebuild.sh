TITLE="Rebuild Quickshell after Qt upgrades"
DESC="Pacman hook: a Quickshell built against an older Qt can crash. Not used with quickshell-git."
GROUP="System" DEVICES="desktop deck"
PKGS=(base-devel git cli11 cmake ninja qt6-shadertools spirv-tools vulkan-headers wayland-protocols)
# Copied, not linked: the hook runs it as root, so it must be root-owned. Rerun install.sh after
# editing scripts/qs-rebuild.
module_install() {
    local hook="[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = qt6-base
Target = quickshell

[Action]
Description = Checking whether Quickshell needs a rebuild for the new Qt...
When = PostTransaction
Exec = /usr/local/bin/qs-rebuild --hook $USER"
    if pacman -Qq quickshell-git &>/dev/null; then
        say "quickshell-git is installed: skipping the rebuild hook (rebuild it with paru after Qt upgrades)"
    elif ! cmp -s "$DOTS/scripts/qs-rebuild" /usr/local/bin/qs-rebuild \
       || [[ "$(cat /etc/pacman.d/hooks/quickshell-rebuild.hook 2>/dev/null)" != "$hook" ]]; then
        sudo install -Dm755 "$DOTS/scripts/qs-rebuild" /usr/local/bin/qs-rebuild
        printf '%s\n' "$hook" | sudo install -Dm644 /dev/stdin /etc/pacman.d/hooks/quickshell-rebuild.hook
        say "Installed Quickshell rebuild hook"
    fi
}
module_remove() {
    if [[ -e /etc/pacman.d/hooks/quickshell-rebuild.hook ]]; then
        sudo rm -f /etc/pacman.d/hooks/quickshell-rebuild.hook /usr/local/bin/qs-rebuild
        say "Removed Quickshell rebuild hook"
    fi
}
