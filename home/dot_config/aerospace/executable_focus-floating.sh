#!/bin/sh
# Cycle focus through ALL floating windows (every workspace, every monitor).
#   focus-floating.sh          -> next floating window
#   focus-floating.sh prev     -> previous floating window
#   focus-floating.sh list     -> print floating windows (debug)
#   DRY_RUN=1 focus-floating.sh -> print the target window instead of focusing it
#
# If the focused window is not floating, the first floating window is focused.
# `aerospace focus --window-id` switches workspace/monitor automatically and
# raises the window above the tiled ones.

AS=/opt/homebrew/bin/aerospace

# Stable order: workspace, then window id.
floating=$("$AS" list-windows --all \
    --format '%{workspace}|%{window-id}|%{window-layout}|%{app-name}|%{window-title}' |
    awk -F'|' '$3 == "floating"' |
    sort -t'|' -k1,1n -k2,2n)

[ -z "$floating" ] && exit 0

if [ "$1" = "list" ]; then
    printf '%s\n' "$floating"
    exit 0
fi

current=$("$AS" list-windows --focused --format '%{window-id}' 2>/dev/null)

target=$(printf '%s\n' "$floating" | awk -F'|' -v cur="$current" -v dir="${1:-next}" '
    { ids[NR] = $2; if ($2 == cur) idx = NR }
    END {
        if (!idx)            n = 1
        else if (dir == "prev") n = (idx == 1) ? NR : idx - 1
        else                 n = idx % NR + 1
        print ids[n]
    }')

if [ -n "$DRY_RUN" ]; then
    echo "current=$current target=$target"
    exit 0
fi

"$AS" focus --window-id "$target"
