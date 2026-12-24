TITLE="Monitor brightness"
DESC="Brightness slider for external monitors (DDC/CI)."
GROUP="Hardware" DEVICES="desktop"
PKGS=(ddcutil)
module_install() { bin monbright; }
module_remove() { unbin monbright; }
