TITLE="Streaming display"
DESC="MoonDeck and Desktop streams open on a headless display in the client's resolution. Needs Sunshine and MoonDeck Buddy; doesn't install them."
GROUP="System" DEVICES=""

# Sunshine's own settings are changed in place: the MoonDeckStream and Desktop apps get the prep command,
# and output_name the display's name. Other apps don't add the display, so they stream a real one.
sunshine_display() {  # sunshine_display on|off; says "changed" if it did
    python3 - "$CFG/sunshine" "$HOME/.local/bin/streamdisplay" "$1" <<'PY'
import json, os, sys
folder, script, on = sys.argv[1], sys.argv[2], sys.argv[3] == "on"
apps_file, conf_file = os.path.join(folder, "apps.json"), os.path.join(folder, "sunshine.conf")
changed = False

def save(path, text):
    global changed
    with open(path + ".new", "w") as f: f.write(text)
    os.replace(path + ".new", path)
    changed = True

if os.path.exists(apps_file):
    config = json.load(open(apps_file))
    before = json.dumps(config)
    found = False
    for app in config.get("apps", []):
        if app.get("name") not in ("MoonDeckStream", "Desktop"): continue
        if app["name"] == "MoonDeckStream": found = True
        elif app.get("cmd") in (None, "", script + " hold"):
            if on: app.update({"cmd": script + " hold", "auto-detach": False})
            elif app.get("cmd"): del app["cmd"]; app.pop("auto-detach", None)
        prep = [c for c in app.get("prep-cmd", []) if script not in c.get("do", "")]
        if on: prep.insert(0, {"do": script + " start", "undo": script + " stop"})
        if prep: app["prep-cmd"] = prep
        else: app.pop("prep-cmd", None)
    if on and not found: print("no-app")
    if json.dumps(config) != before: save(apps_file, json.dumps(config, indent=4) + "\n")
elif on:
    print("no-app")

lines = open(conf_file).read().splitlines() if os.path.exists(conf_file) else []
key = lambda line: line.split("=")[0].strip()
value = lambda line: line.partition("=")[2].strip()
if on:
    wanted = [l for l in lines if key(l) != "output_name"] + ["output_name = MOONDECK"]
else:
    wanted = [l for l in lines if not (key(l) == "output_name" and value(l) == "MOONDECK")]
if sorted(wanted) != sorted(lines) and os.path.isdir(folder): save(conf_file, "".join(l + "\n" for l in wanted))
if changed: print("changed")
PY
}
sunshine_restart() {
    systemctl --user try-restart app-dev.lizardbyte.app.Sunshine.service 2>/dev/null || true
}

module_install() {
    bin streamdisplay
    local did; did="$(sunshine_display on)"
    [[ "$did" != *no-app* ]] || warn "Add the MoonDeckStream app in Sunshine (https://localhost:47990), then rerun this"
    [[ "$did" != *changed* ]] || { sunshine_restart; say "Sunshine streams MoonDeck and Desktop from a headless display"; }
}
module_remove() {
    [[ ! -x "$HOME/.local/bin/streamdisplay" ]] || "$HOME/.local/bin/streamdisplay" stop
    [[ "$(sunshine_display off)" != *changed* ]] || sunshine_restart
    unbin streamdisplay
}
