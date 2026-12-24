TITLE="Spotify"
DESC="Picker in the bar and a local spotifyd player. Needs Premium; log in once from the picker."
GROUP="Apps" DEVICES="desktop deck"
PKGS=(spotifyd)
module_install() { bin spotifyctl; }
module_remove() { unbin spotifyctl; }
