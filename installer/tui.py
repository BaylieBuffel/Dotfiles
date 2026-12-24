#!/usr/bin/env python3
"""Module picker for install.sh (which runs it).

    tui.py MODULES_FILE CHOICE_FILE DEVICE [SELECTED...]

MODULES_FILE has one module per line, tab separated: name, group, title, description, devices it is
on by default for, conflicting modules, packages. The choice is written to CHOICE_FILE, the device
on the first line and then one module per line. Exits with 1 if cancelled.
"""
import curses
import sys
import textwrap
from collections import namedtuple

Module = namedtuple("Module", "name group title desc devices conflicts packages")
DEVICES = {"desktop": "Desktop PC", "deck": "Steam Deck"}
GROUPS = ["Theme", "Apps", "Autostart", "Hardware", "Steam Deck", "System"]
KEYS = "↑↓ move   Space toggle   ←→ device   d defaults   Enter install   q quit"


class Picker:
    def __init__(self, modules, device, selected):
        order = {g: i for i, g in enumerate(GROUPS)}
        self.modules = sorted(modules, key=lambda m: order.get(m.group, len(GROUPS)))
        self.device = device
        self.selected = set(selected)
        self.cursor = 0
        self.top = 0
        self.kept = {device: set(selected)}     # each device's picks, so switching back keeps them
        self.rows = []                          # group headings (str) and module indexes
        for i, m in enumerate(self.modules):
            if i == 0 or m.group != self.modules[i - 1].group:
                self.rows.append(m.group)
            self.rows.append(i)

    def defaults(self):
        return {m.name for m in self.modules if self.device in m.devices}

    def switch_device(self):
        self.kept[self.device] = self.selected
        names = list(DEVICES)
        self.device = names[(names.index(self.device) + 1) % len(names)]
        self.selected = self.kept.get(self.device) or self.defaults()

    def toggle(self):
        m = self.modules[self.cursor]
        if m.name in self.selected:
            self.selected.remove(m.name)
        else:
            self.selected -= set(m.conflicts)
            self.selected.add(m.name)

    def key(self, key):
        """Handle a key; True = install, False = quit, None = carry on."""
        n = len(self.modules)
        if key in (curses.KEY_UP, ord("k")):
            self.cursor = (self.cursor - 1) % n
        elif key in (curses.KEY_DOWN, ord("j")):
            self.cursor = (self.cursor + 1) % n
        elif key == curses.KEY_HOME:
            self.cursor = 0
        elif key == curses.KEY_END:
            self.cursor = n - 1
        elif key == ord(" "):
            self.toggle()
        elif key in (curses.KEY_LEFT, curses.KEY_RIGHT, 9, ord("h"), ord("l")):
            self.switch_device()
        elif key == ord("d"):
            self.selected = self.defaults()
        elif key in (10, 13, curses.KEY_ENTER):
            return True
        elif key in (27, ord("q")):
            return False
        return None

    # ---------- drawing ----------
    def draw(self, win):
        win.erase()
        height, width = win.getmaxyx()

        def put(y, x, text, attr=0):
            if 0 <= y < height and x < width - 1:
                win.addnstr(y, x, text, width - 1 - x, attr)

        accent, green, dim = curses.color_pair(1), curses.color_pair(2), curses.A_DIM
        put(0, 2, "Dotfiles installer", accent | curses.A_BOLD)
        x = 2
        for name, title in DEVICES.items():
            put(2, x, f" {title} ", accent | curses.A_REVERSE | curses.A_BOLD if name == self.device else dim)
            x += len(title) + 4

        m = self.modules[self.cursor]
        notes = textwrap.wrap(m.desc, max(20, width - 5))[:2]
        notes += textwrap.wrap("Packages: " + (", ".join(m.packages) or "none"), max(20, width - 5))[:2]
        footer = 6                              # rule, 4 lines of notes, keys
        room = max(1, height - 4 - footer)
        row = self.rows.index(self.cursor)
        above = row - 1 if isinstance(self.rows[row - 1], str) else row     # keep the heading in view
        self.top = max(min(self.top, above), row - room + 1)
        self.top = max(0, min(self.top, len(self.rows) - room))
        for y, item in enumerate(self.rows[self.top:self.top + room], 4):
            if isinstance(item, str):
                put(y, 2, item, accent | curses.A_BOLD)
                continue
            mod = self.modules[item]
            on, here = mod.name in self.selected, item == self.cursor
            put(y, 2, "›" if here else " ", accent | curses.A_BOLD)
            put(y, 4, "[x]" if on else "[ ]", green | curses.A_BOLD if on else dim)
            put(y, 8, mod.title, curses.A_BOLD if here else 0 if on else dim)
        if self.top > 0:
            put(4, width - 3, "↑", accent)
        if self.top + room < len(self.rows):
            put(3 + room, width - 3, "↓", accent)

        put(height - footer, 2, "─" * (width - 5), dim)
        for i, line in enumerate(notes):
            put(height - footer + 1 + i, 2, line, dim if line.startswith("Packages") else 0)
        put(height - 1, 2, KEYS, accent)
        win.refresh()

    @staticmethod
    def read_key(win):
        """getch(), but arrows in the escape format terminfo doesn't list aren't taken for Esc."""
        key = win.getch()
        if key != 27:
            return key
        win.timeout(50)
        rest = [win.getch()]
        while rest[-1] != -1:
            rest.append(win.getch())
        win.timeout(-1)
        if rest == [-1]:
            return 27
        arrows = {ord("A"): curses.KEY_UP, ord("B"): curses.KEY_DOWN, ord("C"): curses.KEY_RIGHT, ord("D"): curses.KEY_LEFT}
        return arrows.get(rest[1], -1) if rest[0] in (ord("["), ord("O")) else -1

    def run(self, win):
        curses.curs_set(0)
        curses.use_default_colors()
        curses.init_pair(1, curses.COLOR_BLUE, -1)
        curses.init_pair(2, curses.COLOR_GREEN, -1)
        while True:
            self.draw(win)
            done = self.key(self.read_key(win))
            if done is not None:
                return done


def read_modules(path):
    with open(path, encoding="utf-8") as f:
        for line in f:
            name, group, title, desc, devices, conflicts, packages = line.rstrip("\n").split("\t")
            yield Module(name, group, title, desc, devices.split(), conflicts.split(), packages.split())


def main():
    modules_file, choice_file, device, *selected = sys.argv[1:]
    picker = Picker(list(read_modules(modules_file)), device, selected)
    try:
        ok = curses.wrapper(picker.run)
    except KeyboardInterrupt:
        ok = False
    if not ok:
        sys.exit(1)
    with open(choice_file, "w", encoding="utf-8") as f:
        f.write("\n".join([picker.device] + [m.name for m in picker.modules if m.name in picker.selected]) + "\n")


if __name__ == "__main__":
    main()
