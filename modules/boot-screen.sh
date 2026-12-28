TITLE="Boot menu and boot screen"
DESC="Limine's menu, and a boot and shutdown screen, with the desktop's wallpaper, bar and colours."
GROUP="Theme" DEVICES="desktop"
PKGS=(limine mkinitcpio plymouth python-pillow)
# Desktop only: the Deck boots its own way.
# scripts/bootart draws in BOOT_DATA as the user; boot/dotfiles-boot (copied, as it runs as root)
# changes /boot and says there how it keeps a way back. wallcolors runs bootart after each wallpaper,
# and the path unit then dotfiles-boot.
BOOT_DATA=/var/lib/dotfiles-boot
BOOT_THEME=/usr/share/plymouth/themes/minimal
BOOT_TOOL=/usr/local/bin/dotfiles-boot

module_install() {
    local f unit new=no
    if [[ "$DEVICE" == deck ]]; then
        warn "The boot screen is only for the desktop: left the Deck's own as it is"
        return 0
    fi
    bin bootart
    if [[ ! -d "$BOOT_DATA" || ! -O "$BOOT_DATA" ]]; then
        sudo install -d -m755 -o "$USER" "$BOOT_DATA"
    fi
    if ! "$DOTS/scripts/bootart" "$(cat "$STATE/quickshell-minimal/wallpaper" 2>/dev/null)"; then
        warn "Couldn't draw the boot screen: left the boot menu as it is"
        return 0
    fi
    for f in "$DOTS"/boot/plymouth/*; do
        cmp -s "$f" "$BOOT_THEME/$(basename "$f")" || sudo install -Dm644 "$f" "$BOOT_THEME/$(basename "$f")"
    done
    cmp -s "$DOTS/boot/dotfiles-boot" "$BOOT_TOOL" || sudo install -Dm755 "$DOTS/boot/dotfiles-boot" "$BOOT_TOOL"
    if ! sudo "$BOOT_TOOL" install; then
        warn "The boot screen isn't on (see above). The PC starts as before."
        return 0
    fi
    for unit in dotfiles-boot.path dotfiles-boot.service; do
        cmp -s "$DOTS/boot/$unit" "/etc/systemd/system/$unit" && continue
        sudo install -Dm644 "$DOTS/boot/$unit" "/etc/systemd/system/$unit"
        new=yes
    done
    [[ "$new" == no ]] || sudo systemctl daemon-reload
    if ! systemctl is-enabled -q dotfiles-boot.path 2>/dev/null || [[ "$new" == yes ]]; then
        sudo systemctl enable --now dotfiles-boot.path
        say "The boot screen shows from the next boot. If it doesn't start: pick \"no boot screen\" in the boot menu"
    fi
}

module_remove() {
    unbin bootart
    [[ -e "$BOOT_TOOL" ]] || return 0
    if [[ -e /etc/systemd/system/dotfiles-boot.path ]]; then
        sudo systemctl disable --now dotfiles-boot.path
    fi
    if ! sudo "$BOOT_TOOL" remove; then
        warn "Couldn't put the boot menu back; the original is in /boot/EFI/arch-limine/limine.conf.before-dotfiles"
        return 0
    fi
    sudo rm -f /etc/systemd/system/dotfiles-boot.{path,service} "$BOOT_TOOL"
    sudo rm -rf "$BOOT_DATA"
    sudo systemctl daemon-reload
}
