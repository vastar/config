# tmux configuration

tmux setup for the **foot → tmux → nushell** workflow, with a VS Code Dark+-inspired theme and direct `Alt` key bindings.

## Files

| File | Purpose |
|---|---|
| `~/.config/tmux/tmux.conf` | main configuration |
| `~/.config/tmux/pane-swap.sh` | directional pane swap helper |
| `~/.config/tmux/pane-to-window.sh` | move the current pane to a selected window |
| `~/.config/tmux/popout.sh` | pop out a pane/window into a new foot window |
| `~/.config/tmux/kwin/tmux-popout/` | KWin script that places popout windows on a suitable monitor |
| `~/.config/tmux/README.md` | this documentation |

tmux loads the file automatically from `$XDG_CONFIG_HOME/tmux/tmux.conf`.

The KWin script lives under the tmux configuration and is symlinked from `~/.local/share/kwin/scripts/tmux-popout`.

The helper scripts are referenced from `tmux.conf` through `~/.config/tmux/...`; tmux expands the home directory when loading the configuration.

## Requirements

- tmux 3.8+ (tested on 3.8a);
- a true-color terminal (foot);
- nushell at `/usr/bin/nu`;
- KDE Plasma 6 with KWin for the popout feature;
- the KWin script `tmux-popout` enabled;
- for foot integration, `~/.config/foot/foot.ini` should contain:

```ini
shell=/usr/bin/tmux new-session -A -s main
```

## General settings

- `default-terminal` is `tmux-256color`, RGB and extended keys (`extkeys`) enabled;
- `extended-keys on` lets tmux request `modifyOtherKeys` from the terminal, so `Ctrl+Alt+1…9`, `Ctrl+Alt+HJKL`, and `Alt+[`/`Alt+]` arrive as distinct keys;
- `default-shell` is `/usr/bin/nu`;
- windows and panes are numbered from 1;
- `renumber-windows on`;
- scrollback is 50,000 lines;
- mouse is enabled: scrolling, pane selection, resizing;
- `escape-time 0`;
- clipboard through OSC 52;
- copy-mode uses vi keys;
- pane background is `default`, so foot transparency and blur show through.

## Closing tmux

Enabled:

```tmux
set -s exit-unattached on
```

When the last client (the last foot window) closes, the tmux server exits together with all sessions.

Consequences:

- `Ctrl+b`, then `d` (detach) also terminates tmux and all processes inside it;
- sessions created with `tmux new-session -d` exit immediately;
- F9 in Double Commander creates an attached session, so it keeps working.

## Regular key bindings

Prefix: `Ctrl+b`. Press and release it, then press the key.

| Action | Keys |
|---|---|
| New window in the current directory | `Ctrl+b`, `c` |
| Vertical split | `Ctrl+b`, `%` |
| Horizontal split | `Ctrl+b`, `"` |
| Split in the current directory | `Ctrl+b`, `\|` or `-` |
| Reload configuration | `Ctrl+b`, `r` |
| Next / previous window | `Ctrl+b`, `n` / `p` |
| Last active window | `Ctrl+b`, `l` |
| Window list | `Ctrl+b`, `w` |
| Rename window | `Ctrl+b`, `,` |
| Close window | `Ctrl+b`, `&`, confirm |
| Close pane | `Ctrl+b`, `x`, confirm |
| Zoom pane / restore | `Ctrl+b`, `z` |
| Copy-mode | `Ctrl+b`, `[`; exit with `q` |
| tmux command prompt | `Ctrl+b`, `:` |

## Direct Alt key bindings

All shortcuts work directly in normal mode, without modal modes or a prefix key.

| Keys | Action |
|---|---|
| `Alt+h` / `Alt+j` / `Alt+k` / `Alt+l` | move focus left / down / up / right between panes |
| `Alt+H` / `Alt+J` / `Alt+K` / `Alt+L` | swap the current pane with its neighbor in that direction |
| `Ctrl+Alt+h/j/k/l` | resize by 1 cell in that direction |
| `Ctrl+Alt+H/J/K/L` | resize by 5 cells in that direction |
| `Alt+s` | split horizontally (new pane below) in the current directory |
| `Alt+v` | split vertically (new pane to the right) in the current directory |
| `Alt+t` | new tab (window) in the current directory |
| `Alt+T` | break the current pane out into a new tab (without confirmation) |
| `Alt+[` / `Alt+]` | previous / next tab (left / right) |
| `Alt+{` / `Alt+}` | move the current tab left / right; focus follows it |
| `Alt+c` | close the current pane (without confirmation) |
| `Alt+C` | close the current tab (without confirmation) |
| `Alt+w` | pop out the current pane into a new foot window |
| `Alt+W` | pop out the current tab into a new foot window |
| `Alt+1`…`Alt+9` | select tab (window) by number |
| `Alt+!` … `Alt+(` | select pane by number and flash pane numbers for 350 ms |
| `Ctrl+Alt+1`…`Ctrl+Alt+9` | move the current pane to tab (window) 1…9 |

Focus stays on the moved pane after a directional swap. At an edge with no neighboring pane, nothing happens.
Moving a pane to the current tab or a non-existent tab does nothing.

Both legacy terminal encodings and extended keys (`modifyOtherKeys=2` / kitty keyboard protocol) are bound. In extended mode Shift is reported as a separate modifier, so tmux key names look like `C-M-S-H`, `M-S-H`, `M-S-1`, etc.; these variants are bound alongside the legacy ones.

> After enabling `extended-keys` for the first time, tmux only requests extended keys when a client attaches. Reloading the config in an already-attached foot window does not re-send the request. Open a new foot window (it attaches to the same `main` session), use it, then close the old one. Because of `exit-unattached on`, open the new window before closing the old one.

### Russian keyboard layout

The same shortcuts are also bound on the Russian layout:

| Keys | Action |
|---|---|
| `Alt+р/о/л/д` | move between panes |
| `Alt+Р/О/Л/Д` | swap panes directionally |
| `Ctrl+Alt+р/о/л/д` | resize by 1 cell |
| `Ctrl+Alt+Р/О/Л/Д` | resize by 5 cells |
| `Alt+ы` / `Alt+м` | split horizontally / vertically |
| `Alt+е` / `Alt+Е` | new tab / break pane into a new tab |
| `Alt+х` / `Alt+ъ` | previous / next tab |
| `Alt+Х` / `Alt+Ъ` | move tab left / right |
| `Alt+с` / `Alt+С` | close pane / close tab |
| `Alt+ц` / `Alt+Ц` | pop out pane / pop out tab |

Shift+Alt+digits (select pane by number) use the shifted symbols:

- US: `! @ # $ % ^ & * (`
- RU: `! " № ; % : ? * (`

| Number | US | RU |
|---|---|---|
| 1 | `!` | `!` |
| 2 | `@` | `"` |
| 3 | `#` | `№` |
| 4 | `$` | `;` |
| 5 | `%` | `%` |
| 6 | `^` | `:` |
| 7 | `&` | `?` |
| 8 | `*` | `*` |
| 9 | `(` | `(` |

### Popout to a new Plasma window

This feature is available only on KDE Plasma with KWin. On any other desktop the `Alt+w` / `Alt+W` shortcuts exit silently and do nothing.

- `Alt+w` — move the current pane into a new maximized foot window;
- `Alt+W` — move the current window (tab) into a new maximized foot window.

The pane or window is moved, not copied. Its tmux session and processes continue in the new foot window.

Monitor selection:

1. If there is only one monitor, the window stays on it.
2. Otherwise the first monitor without foot windows is chosen.
3. If every monitor already has a foot window, the next monitor after the current one is chosen, wrapping around.

The monitor choice is implemented by the `tmux-popout` KWin script. It uses the app-id of the new foot window and `workspace.screens` order.

The new foot window runs its own tmux session. When that foot window closes, the popout tmux session is killed.

Closing the last pane or tab of the original session may also close the original foot window.

## Status bar and theme

- VS Code Dark+ background;
- the bar background itself is transparent; colored elements are kept;
- session name in a blue `#007acc` block;
- active window background `#264f78`;
- inactive windows use gray text;
- messages use `#252526`;
- copy-mode and mode-style are blue;
- the right side contains the date/time.

Transparency and blur are provided by foot (`alpha`, `blur`). tmux uses the terminal `default` background, so it does not block the effect.

## Reloading the configuration

From tmux:

```text
Ctrl+b, r
```

Or from outside:

```bash
tmux source-file ~/.config/tmux/tmux.conf
```

Warning: because of `exit-unattached on`, running `source-file` with no attached clients will terminate the tmux server. Reload from an attached client.

## Troubleshooting

- The shortcuts use `Alt`. KDE does not bind these combinations by default (only `Alt+Shift+F12` is used), but individual applications may intercept some of them.
- `Alt+[` / `Alt+]`, `Ctrl+Alt+digit`, and `Ctrl+Alt+Shift+letter` rely on extended keys (`terminal-features extkeys` + `extended-keys on`), which are enabled in the config; if the outer terminal does not support `modifyOtherKeys`/kitty keyboard reporting, these combinations may not reach tmux distinctly.
- If an Alt combination does not reach tmux, check KDE global shortcuts and the terminal's Alt handling.
- `Alt+c` and `Alt+C` close a pane/tab immediately; replace `kill-pane`/`kill-window` with `confirm-before` if confirmation is preferred.
- If a Shift+digit does not work, check the keyboard layout: separate RU symbol variants are bound.
- Popout (`Alt+w`/`Alt+W`) only works on KDE Plasma; elsewhere it silently does nothing.
- Check the KWin script:
  ```bash
  qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded tmux-popout
  ```
  It should print `true`. Enable it in System Settings → Window Management → KWin Scripts, or set `tmux-popoutEnabled=true` in `[Plugins]` of `~/.config/kwinrc` and run `qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure`.
- If a popout opens on the wrong monitor, check the `workspace.screens` order and the `tmux-popout` messages in `journalctl --user -b`.
- Directional swap, pane-to-window moves, and popout use helper scripts; make sure they are executable.
