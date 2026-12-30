TITLE="Steam Deck and Controller buttons"
DESC="On the Deck and the Steam Controller: the \"...\" button opens the quick access panel (L1 and R1 change its tabs) and the Steam button the start menu. Hold \"...\" and push the left stick up or down for brightness."
GROUP="Hardware" DEVICES="desktop deck"
module_install() { bin deckbuttons; }
module_remove() { unbin deckbuttons; }
