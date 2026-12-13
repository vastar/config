# tmux configuration

tmux setup for the **foot → tmux → nushell** workflow, with a VS Code Dark+-inspired theme and Vim-style modal controls.

## Files

| File | Purpose |
|---|---|
| `~/.config/tmux/tmux.conf` | main configuration |
| `~/.config/tmux/pane-swap.sh` | directional pane swap and swap by pane number |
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

- `default-terminal` is `tmux-256color`, RGB enabled;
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

## Alt selection outside modal modes

These shortcuts work in normal mode, outside the `MOVE`/`SWAP`/`RESIZE`/`SPLIT`/`WINDOW` modes.

| Keys | Action |
|---|---|
| `Alt+1`…`Alt+9` | select window (tab) by number |
| `Shift+Alt+1`…`Shift+Alt+9` | select pane by number and flash pane numbers for 350 ms |

Shift+Alt+digits use the shifted symbols:

- US: `! @ # $ % ^ & * (`
- RU: `! " № ; % : ? * (`

`Alt+0` still exits modal mode. Inside a modal mode these Alt+digit shortcuts are intentionally ignored.

## Alt modal modes

Modes are flat: switch to any mode directly with `Alt`, without nested submode letters. The Alt selectors work from normal mode and from any other mode.

| Keys | Mode |
|---|---|
| `Alt+m` | MOVE |
| `Alt+x` | SWAP |
| `Alt+r` | RESIZE |
| `Alt+s` | SPLIT |
| `Alt+w` | WINDOW |
| `Alt+0` | exit to normal mode |

Exit is also available with `q` or `Esc`.

The right side of the status bar shows the current mode: `MOVE`, `SWAP`, `RESIZE`, `SPLIT`, `WINDOW`.

Other keys are ignored in a mode (the `Any` binding), so accidental input does not reach the shell.

Russian layout:

- `Alt+ь` / `Alt+ч` / `Alt+к` / `Alt+ы` / `Alt+ц` — MOVE / SWAP / RESIZE / SPLIT / WINDOW;
- `Alt+0` — exit;
- `h/j/k/l` → `р/о/л/д`;
- `q` → `й`;
- `H/J/K/L` → `Р/О/Л/Д`;
- in SPLIT mode: `d` → `в`;
- in WINDOW mode: `t/T/d/w/W` → `е/Е/в/ц/Ц`.

### MOVE — pane navigation (`Alt+m`)

| Keys | Action |
|---|---|
| `h` / `j` / `k` / `l` | pane left / down / up / right |
| `1`…`9` | select pane by number |

### SWAP — swapping panes (`Alt+x`)

| Keys | Action |
|---|---|
| `h/j/k/l` | swap the current pane with its neighbor in that direction |
| `1`…`9` | swap with pane N |

Focus stays on the moved pane. At an edge with no neighboring pane, nothing happens.

### RESIZE — resizing (`Alt+r`)

| Keys | Action |
|---|---|
| `h/j/k/l` | resize by 1 cell |
| `H/J/K/L` | resize by 5 cells |

### SPLIT — creating splits (`Alt+s`)

| Keys | Action |
|---|---|
| `h` | new split on the left |
| `l` | new split on the right |
| `j` | new split below |
| `k` | new split above |
| `d` | close the current pane |

The mode stays active after creating a split. `d` closes the current pane without confirmation.

### WINDOW — tabs (`Alt+w`)

| Keys | Action |
|---|---|
| `h` / `l` | previous / next window |
| `j` / `k` | also switch windows |
| `1`…`9` | select window by number |
| `H` / `L` | move the current window left / right; focus follows it |
| `t` | new window in the current directory |
| `T` | break the current pane out into a new window |
| `d` | close the current window without confirmation |
| `Shift+1`…`Shift+9` | move the current pane into window 1…9 |
| `w` | pop out the current pane into a new foot window |
| `W` | pop out the current window into a new foot window |

Shift+digits are supported in both US and RU layouts:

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

This feature is available only on KDE Plasma with KWin. On any other desktop the `w` and `W` shortcuts exit silently and do nothing.

- `Alt+w`, then `w` — move the current pane into a new maximized foot window;
- `Alt+w`, then `W` — move the current window (tab) into a new maximized foot window.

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
- the right side contains the mode indicator and date/time.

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

- Mode switching uses `Alt`. KDE does not bind `Alt+m/x/r/s/w` by default, but individual applications may.
- Caps Lock is not visible to tmux; reset modes with `Alt+0`, `Esc` or `q`.
- If an Alt combination does not reach tmux, check KDE global shortcuts and the terminal's Alt handling.
- If the mode indicator does not update, make sure a client is attached and run `tmux refresh-client -S` from inside.
- If a Shift+digit does not work, check the keyboard layout: separate RU symbol variants are bound.
- `d` in WINDOW mode closes the window immediately; replace the command with `confirm-before` if confirmation is preferred.
- Popout (`w`/`W`) only works on KDE Plasma; elsewhere it silently does nothing.
- Check the KWin script:
  ```bash
  qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded tmux-popout
  ```
  It should print `true`. Enable it in System Settings → Window Management → KWin Scripts, or set `tmux-popoutEnabled=true` in `[Plugins]` of `~/.config/kwinrc` and run `qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure`.
- If a popout opens on the wrong monitor, check the `workspace.screens` order and the `tmux-popout` messages in `journalctl --user -b`.
- Directional swap, pane-to-window moves, and popout use helper scripts; make sure they are executable.
