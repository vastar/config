/*
 * Place tmux popout foot windows on a suitable output.
 *
 * Popout windows use app-id tmux-popout-<current-output>-<session>.
 * A window goes to the first output without foot windows; if every output
 * already has one, it goes to the next output after the current one.
 */

const PREFIX = "tmux-popout-";
const handled = new WeakSet();

function windowClass(win) {
    return String(win.resourceClass || win.desktopFileName || "");
}

function isPopout(win) {
    return windowClass(win).startsWith(PREFIX);
}

function isFootWindow(win) {
    return windowClass(win).startsWith("foot");
}

function currentOutputForId(id) {
    const rest = id.slice(PREFIX.length);
    let match = null;
    for (const screen of workspace.screens) {
        if (rest === screen.name || rest.startsWith(screen.name + "-")) {
            if (!match || screen.name.length > match.name.length) {
                match = screen;
            }
        }
    }
    return match;
}

function countFootWindows(popout) {
    const counts = {};
    for (const screen of workspace.screens) {
        counts[screen.name] = 0;
    }
    for (const win of workspace.windowList()) {
        if (win === popout) {
            continue;
        }
        if (!isFootWindow(win) && !isPopout(win)) {
            continue;
        }
        const out = win.output;
        if (out && counts[out.name] !== undefined) {
            counts[out.name] += 1;
        }
    }
    return counts;
}

function chooseTarget(current, popout) {
    const screens = workspace.screens;
    if (screens.length <= 1) {
        return screens[0] || null;
    }
    const counts = countFootWindows(popout);
    for (const screen of screens) {
        if (counts[screen.name] === 0) {
            return screen;
        }
    }
    const index = current ? screens.findIndex((s) => s.name === current.name) : -1;
    return screens[(index + 1) % screens.length];
}

function place(win) {
    const id = windowClass(win);
    if (!id.startsWith(PREFIX) || handled.has(win)) {
        return;
    }
    const current = currentOutputForId(id);
    const target = chooseTarget(current, win);
    if (!target) {
        return;
    }
    handled.add(win);
    workspace.sendClientToScreen(win, target);
    if (typeof win.setMaximize === "function") {
        win.setMaximize(true, true);
    }
    workspace.activeWindow = win;
    console.info("tmux-popout: placed " + id + " on " + target.name);
}

function main() {
    workspace.windowList().forEach(place);
    workspace.windowAdded.connect(place);
}

main();
