// SPDX-License-Identifier: GPL-2.0-or-later

import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';

const MODIFIERS = Clutter.ModifierType.CONTROL_MASK | Clutter.ModifierType.MOD1_MASK |
    Clutter.ModifierType.SHIFT_MASK | Clutter.ModifierType.SUPER_MASK;
// Wait this long at most for the shortcut's keys to be let go.
const RELEASE_POLL_MS = 20;
const RELEASE_POLLS = 50;
const TOP_MARGIN = 80;
const WIDTH = 520;

// Nothing in this box is ever under the pointer: the pointer passes over it
// to the windows below, so clicks reach them and the pointer keeps its shape.
const UnpickableBox = GObject.registerClass(
class UnpickableBox extends St.BoxLayout {
    vfunc_pick(_context) {}
});

/**
 * A text box GNOME Shell draws above everything, left out of screen
 * captures. It takes the keyboard without a grab and without moving window
 * focus: the focused window keeps its focus, title bar and caret, and only
 * stops receiving keys while the box is open. The pointer is not grabbed and
 * its shape never changes.
 */
export class PrivatePrompt {
    /**
     * @param {string} title - shown above the box
     * @param {string} placeholder - shown in the empty box
     * @param {(text: ?string) => void} onDone - the text on Enter, null otherwise
     */
    constructor(title, placeholder, onDone) {
        this._onDone = onDone;
        this._box = new UnpickableBox({
            orientation: Clutter.Orientation.VERTICAL,
            style: 'background-color: rgba(20, 22, 28, 0.94); border-radius: 12px; ' +
                `padding: 14px; spacing: 8px; width: ${WIDTH}px;`,
        });
        this._box.set_capture_exclusion(Clutter.CaptureExclusion.HIDDEN);
        this._box.add_child(new St.Label({
            text: title,
            style: 'color: #969caa; font-size: 10pt;',
        }));
        // Key events only reach reactive actors; the box keeps the pointer off.
        this._entry = new St.Entry({
            hint_text: placeholder,
            can_focus: true,
            style: 'font-size: 12pt;',
        });
        this._box.add_child(this._entry);

        const text = this._entry.clutter_text;
        text.connectObject(
            'activate', () => this._finish(text.get_text()),
            'key-press-event', (_actor, event) => {
                if (event.get_key_symbol() !== Clutter.KEY_Escape)
                    return Clutter.EVENT_PROPAGATE;
                this._finish(null);
                return Clutter.EVENT_STOP;
            },
            'key-focus-out', () => this._finish(null),
            this);
        global.display.connectObject('notify::focus-window', () => this._finish(null), this);

        Main.layoutManager.uiGroup.add_child(this._box);
        const monitor = Main.layoutManager.primaryMonitor;
        this._box.set_position(
            monitor.x + Math.round((monitor.width - WIDTH) / 2),
            monitor.y + TOP_MARGIN);
        this._focusWhenReleased(RELEASE_POLLS);
    }

    // Take the keyboard once the shortcut's modifiers are let go, so the
    // focused app sees them released and does not think they are held.
    _focusWhenReleased(pollsLeft) {
        const [, , mods] = global.get_pointer();

        if ((mods & MODIFIERS) === 0 || pollsLeft === 0) {
            this._pollId = 0;
            this._entry.clutter_text.grab_key_focus();
            return;
        }
        this._pollId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, RELEASE_POLL_MS, () => {
            this._focusWhenReleased(pollsLeft - 1);
            return GLib.SOURCE_REMOVE;
        });
    }

    /** Closes the box as cancelled. */
    cancel() {
        this._finish(null);
    }

    _finish(text) {
        if (!this._box)
            return;

        if (this._pollId)
            GLib.source_remove(this._pollId);
        this._entry.clutter_text.disconnectObject(this);
        global.display.disconnectObject(this);
        if (global.stage.get_key_focus() === this._entry.clutter_text)
            global.stage.set_key_focus(null);
        this._box.destroy();
        this._box = null;
        this._entry = null;
        this._onDone(text);
    }
}
