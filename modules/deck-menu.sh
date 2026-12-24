TITLE="Game Mode style menu"
DESC="Side panel on the \"...\" button (SUPER+SHIFT+A) with performance, TDP and music tabs."
GROUP="Steam Deck" DEVICES="deck"
module_install() { bin deckbuttons; }
module_remove() { unbin deckbuttons; }
