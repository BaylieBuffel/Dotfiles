TITLE="Womier SK80 keyboard RGB"
DESC="Keyboard lighting in the wallpaper's colour. Gets the driver from GitHub and adds a udev rule."
GROUP="Hardware" DEVICES="desktop deck"
PKGS=(git python-pyusb)
module_install() {
    local dir rule=/etc/udev/rules.d/99-womier-sk80.rules
    dir="$(source_repo womier-sk80 bin/sk80ctl)"
    link "$dir/bin/sk80ctl" "$HOME/.local/bin/sk80ctl"
    if ! cmp -s "$dir/udev/99-womier-sk80.rules" "$rule"; then
        sudo install -Dm644 "$dir/udev/99-womier-sk80.rules" "$rule"
        sudo udevadm control --reload-rules && sudo udevadm trigger --attr-match=idVendor=05ac
        say "Installed SK80 udev rule"
    fi
}
