function fish_greeting
    set -l cols (tput cols 2>/dev/null)
    test -n "$cols"; or set cols 80
    set -l msg "welcome back "(whoami)
    set_color blue
    echo "$msg" | string pad --center --width $cols
    set_color normal
    if command -v fastfetch &>/dev/null
        set -l ff_width (fastfetch --logo-padding-left 0 2>/dev/null | string replace -ra '\e\[[0-9;]*[A-Za-z]' '' | awk '{ if (length($0) > m) m = length($0) } END { print m }')
        set -l pad (math "floor(($cols - $ff_width) / 2)")
        test "$pad" -lt 0; and set pad 0
        fastfetch --logo-padding-left $pad
    end
end
