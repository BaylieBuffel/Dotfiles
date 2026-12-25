TITLE="Cooler LCD"
DESC="ASUS TUF LC III 360 screen with its own menu in the settings. Gets TUF-LCD from GitHub, adds a udev rule."
GROUP="Hardware" DEVICES="desktop"
PKGS=(git python-pyusb python-pillow python-psutil pyside6 noto-fonts ffmpeg)
# The udev rule lets the logged-in user write to it; its number must be below 73, where systemd
# applies uaccess.
module_install() {
    local dir rule='SUBSYSTEM=="usb", ATTR{idVendor}=="0b05", ATTR{idProduct}=="1c7b", MODE="0660", TAG+="uaccess"'
    dir="$(source_repo TUF-LCD tuf_lcd.py)"
    link "$dir/tuf_lcd.py" "$HOME/.local/bin/tuf_lcd"
    bin tuflcd
    if [[ "$(cat /etc/udev/rules.d/70-tuf-lcd.rules 2>/dev/null)" != "$rule" ]]; then
        printf '%s\n' "$rule" | sudo install -Dm644 /dev/stdin /etc/udev/rules.d/70-tuf-lcd.rules
        sudo udevadm control --reload-rules
        sudo udevadm trigger --subsystem-match=usb --attr-match=idVendor=0b05 --attr-match=idProduct=1c7b
        say "Installed TUF LCD udev rule"
    fi
}
module_remove() {
    systemctl --user stop tuf-lcd.service &>/dev/null || true
    unbin tuflcd
}
