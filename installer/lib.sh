# Shared by install.sh, modules/*.sh and browser/setup.sh. Source it, don't run it.
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}"
STAMP="$(date +%Y%m%d-%H%M%S)"

say() { printf '\e[1;34m::\e[0m %s\n' "$*"; }
warn() { printf '\e[1;33m!!\e[0m %s\n' "$*" >&2; }

# Whether a link points into this repo or one of the two it replaced
ours() {
    [[ -L "$1" ]] || return 1
    case "$(readlink "$1")" in
        "$DOTS"/*|*/Desktop-Dotfiles/*|*/Deck-Dotfiles/*) return 0 ;;
    esac
    return 1
}

# Link a file/dir into place, backing up whatever is there (except our own old links)
link() {
    local src="$1" dst="$2"
    [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]] && return 0
    mkdir -p "$(dirname "$dst")"
    if ours "$dst"; then
        rm "$dst"
    elif [[ -e "$dst" || -L "$dst" ]]; then
        mv "$dst" "$dst.bak-$STAMP"
        say "Backed up $dst -> $dst.bak-$STAMP"
    fi
    ln -s "$src" "$dst"
    say "Linked $dst"
}

# Remove links made by link(); anything that isn't ours is left alone
unlink_ours() {
    local dst
    for dst in "$@"; do
        ours "$dst" || continue
        rm "$dst"
        say "Unlinked $dst"
    done
}

bin() { local s; for s in "$@"; do link "$DOTS/scripts/$s" "$HOME/.local/bin/$s"; done; }
unbin() { local s; for s in "$@"; do unlink_ours "$HOME/.local/bin/$s"; done; }

ini_set() {  # ini_set FILE SECTION KEY VALUE
    python3 - "$@" <<'PY'
import configparser, os, sys
f, sec, key, val = sys.argv[1:]
c = configparser.ConfigParser(interpolation=None); c.optionxform = str
c.read(f)
if not c.has_section(sec): c.add_section(sec)
c[sec][key] = val
os.makedirs(os.path.dirname(f) or ".", exist_ok=True)
with open(f, "w") as out: c.write(out, space_around_delimiters=False)
PY
}

# Path of a GitHub repo of BaylieBuffel's: the working copy in ~/Projects if it has FILE,
# else a clone in ~/.local/src
source_repo() {  # source_repo NAME FILE
    local dir="$HOME/Projects/$1"
    [[ -e "$dir/$2" ]] || dir="$HOME/.local/src/$1"
    [[ -d "$dir" ]] || git clone -q --depth 1 "https://github.com/BaylieBuffel/$1" "$dir" >&2
    printf '%s\n' "$dir"
}
