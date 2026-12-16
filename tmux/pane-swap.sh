#!/bin/sh
# Directional pane swap helper for the tmux Alt+H/J/K/L bindings.
# Usage: pane-swap.sh <h|j|k|l|1-9> <current-pane-id>

set -eu

arg="${1:?direction or pane index required}"
cur="${2:-}"
[ -n "$cur" ] || cur=$(tmux display-message -p '#{pane_id}')

win=$(tmux display-message -p -t "$cur" '#{window_id}')

case "$arg" in
  h) flag=-L ;;
  j) flag=-D ;;
  k) flag=-U ;;
  l) flag=-R ;;
  [1-9])
    other=$(tmux list-panes -t "$win" -F '#{pane_id} #{pane_index}' |
      awk -v n="$arg" '$2 == n { print $1; exit }')
    if [ -n "${other:-}" ] && [ "$other" != "$cur" ]; then
      tmux swap-pane -s "$cur" -t "$other"
      tmux select-pane -t "$cur"
    fi
    exit 0
    ;;
  *)
    exit 0
    ;;
esac

# Selecting in a direction moves the active pane; read it back.
tmux select-pane -t "$cur" "$flag"
other=$(tmux list-panes -t "$win" -F '#{pane_id} #{pane_active}' |
  awk '$2 == 1 { print $1; exit }')

if [ -n "${other:-}" ] && [ "$other" != "$cur" ]; then
  tmux swap-pane -s "$cur" -t "$other"
  tmux select-pane -t "$cur"
fi
