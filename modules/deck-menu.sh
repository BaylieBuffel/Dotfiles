TITLE="Game Mode style menu"
DESC="Side panel on the \"...\" button (SUPER+SHIFT+A) with performance, TDP and music tabs. Hold \"...\" and push the left stick up or down for brightness. The Steam button opens the start menu."
GROUP="Steam Deck" DEVICES="deck"
module_install() { bin deckbuttons; }
module_remove() { unbin deckbuttons; }
