TITLE="Qt theme: qt6ct"
DESC="Dark Qt apps in the wallpaper's colours, without any KDE Plasma packages."
GROUP="Theme" DEVICES="desktop"
CONFLICTS="theme-kde"
PKGS=(qt6ct)
# The palette comes from the wallpaper (wallcolors); until it has run, it is a copy of qt6ct's
# "darker" palette. An existing qt6ct.conf keeps everything but that stock palette and an unset
# icon theme.
module_install() {
    local conf="$CFG/qt6ct/qt6ct.conf" colors="$CFG/qt6ct/wallcolors.conf"
    mkdir -p "$CFG/qt6ct"
    [[ -f "$colors" ]] || install -m644 /usr/share/qt6ct/colors/darker.conf "$colors"
    if [[ ! -f "$conf" ]]; then
        printf '%s\n' '[Appearance]' 'custom_palette=true' "color_scheme_path=$colors" \
            'icon_theme=Papirus-Dark' 'style=Fusion' > "$conf"
        say "Wrote a dark qt6ct config for Qt apps"
    else
        if grep -q '^color_scheme_path=/usr/share/qt6ct/colors/darker.conf$' "$conf"; then
            ini_set "$conf" Appearance color_scheme_path "$colors"
        fi
        grep -q '^icon_theme=' "$conf" || ini_set "$conf" Appearance icon_theme Papirus-Dark
    fi
}
