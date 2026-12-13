#!/bin/sh
# Move the current pane into the selected window of the current session.
# Usage: pane-to-window.sh <window-index>

set -eu

n="${1:?window index required}"
cur="${2:-}"
[ -n "$cur" ] || cur=$(tmux display-message -p '#{pane_id}')
sid=$(tmux display-message -p -t "$cur" '#{session_id}')
cur_win=$(tmux display-message -p -t "$cur" '#{window_index}')

# Nothing to do if the target is the current window or does not exist.
[ "$cur_win" = "$n" ] && exit 0
tmux list-windows -t "$sid" -F '#{window_index}' |
  awk -v n="$n" '$1 == n { found = 1 } END { exit found ? 0 : 1 }' || exit 0

tmux join-pane -s "$cur" -t "$sid:$n"
tmux select-pane -t "$cur"
