TITLE="On-screen keyboard"
DESC="Touch keyboard on SUPER+K; with Steam Input it also replaces Steam's own (Steam+X)."
GROUP="Steam Deck" DEVICES="deck"
PKGS=(python-evdev)
module_install() { bin vkeys; }
module_remove() { unbin vkeys; }
