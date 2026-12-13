#!/bin/sh
# Pop out a tmux pane or window into a new foot window (KDE Plasma only).
#
# Usage:
#   popout.sh pane   <pane-id>   <session-id>
#   popout.sh window <window-id> <session-id>
#
# Outside KDE Plasma this script exits silently without creating anything.

set -u

kind="${1:-}"
target="${2:-}"
origin_session="${3:-}"

# KDE Plasma / KWin guard. Do nothing outside Plasma.
case "${XDG_CURRENT_DESKTOP:-} ${DESKTOP_SESSION:-} ${KDE_FULL_SESSION:-}" in
    *KDE*|*kde*|*Plasma*|*plasma*) ;;
    *) exit 0 ;;
esac

command -v foot >/dev/null 2>&1 || exit 0
command -v qdbus6 >/dev/null 2>&1 || exit 0
current_output=$(qdbus6 org.kde.KWin /KWin org.kde.KWin.activeOutputName 2>/dev/null) || exit 0
[ -n "$current_output" ] || exit 0

case "$kind" in
    pane|window) ;;
    *) exit 0 ;;
esac
[ -n "$target" ] || exit 0

stamp=$(date +%s)
sess="popout-${stamp}-$$"
cwd=$(tmux display-message -p -t "$target" '#{pane_current_path}' 2>/dev/null || pwd)

# Create a detached session with a sleeping placeholder pane.
tmux new-session -d -s "$sess" -c "$cwd" sh -c 'exec sleep 300' 2>/dev/null || exit 0
placeholder=$(tmux display-message -p -t "$sess:1" '#{pane_id}' 2>/dev/null)
if [ -z "$placeholder" ]; then
    tmux kill-session -t "$sess" 2>/dev/null
    exit 0
fi

appid="tmux-popout-${current_output}-${sess}"
env -u TMUX -u TMUX_PANE \
    foot -a "$appid" -T "tmux popout" \
    sh -c 'tmux attach -t "$1"; tmux kill-session -t "$1" 2>/dev/null' sh "$sess" \
    >/dev/null 2>&1 &
foot_pid=$!

# Wait for the new tmux client to attach.
attached=0
i=0
while [ "$i" -lt 50 ]; do
    if tmux list-clients -t "$sess" -F '#{client_name}' 2>/dev/null | grep -q .; then
        attached=1
        break
    fi
    if ! kill -0 "$foot_pid" 2>/dev/null; then
        break
    fi
    sleep 0.1
    i=$((i + 1))
done

if [ "$attached" -ne 1 ]; then
    tmux kill-session -t "$sess" 2>/dev/null
    exit 0
fi

if [ "$kind" = pane ]; then
    if ! tmux join-pane -s "$target" -t "$sess:1" 2>/dev/null; then
        tmux kill-session -t "$sess" 2>/dev/null
        exit 0
    fi
    tmux kill-pane -t "$placeholder" 2>/dev/null
    tmux select-window -t "$sess:1" 2>/dev/null
    tmux select-pane -t "$target" 2>/dev/null
else
    if ! tmux move-window -s "$target" -t "$sess:2" 2>/dev/null; then
        tmux kill-session -t "$sess" 2>/dev/null
        exit 0
    fi
    tmux kill-window -t "$sess:1" 2>/dev/null
    tmux select-window -t "$target" 2>/dev/null
fi

# Keep the origin session readable for debugging; it is intentionally unused.
: "${origin_session:-}"
