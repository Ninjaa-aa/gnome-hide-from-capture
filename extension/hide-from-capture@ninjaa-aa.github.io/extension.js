// SPDX-License-Identifier: GPL-2.0-or-later

import Clutter from 'gi://Clutter';
import Meta from 'gi://Meta';
import Shell from 'gi://Shell';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

import {createMatcher, ownsWindow} from './matching.js';
import {Service} from './service.js';

/**
 * Keeps the windows of the apps listed in the hidden-apps setting out of
 * screen captures and window lists. Needs Mutter with the capture exclusion
 * API (meta_window_set_capture_exclusion); without it, it does nothing.
 *
 * It stays enabled in the unlock-dialog session mode: otherwise GNOME Shell
 * disables it as the screen locks, and the hidden windows would show in a
 * running screen share before the lock screen covers them. It adds nothing
 * to the lock screen.
 */
export default class HideFromCaptureExtension extends Extension {
    enable() {
        if (typeof Meta.Window.prototype.set_capture_exclusion !== 'function') {
            console.warn(`${this.metadata.name}: Mutter has no capture exclusion support, doing nothing`);
            return;
        }

        this._settings = this.getSettings();
        this._tracker = Shell.WindowTracker.get_default();
        this._trackedWindows = new Set();
        this._hiddenWindows = new Set();
        this._updateMatcher();

        this._settings.connectObject('changed::hidden-apps', () => {
            this._updateMatcher();
            this._syncAllWindows();
        }, this);
        this._tracker.connectObject('tracked-windows-changed',
            () => this._syncAllWindows(), this);
        global.display.connectObject('window-created',
            (_display, window) => this._trackWindow(window), this);

        for (const window of global.display.list_all_windows())
            this._trackWindow(window);

        this._service = new Service(
            pid => ownsWindow(this._hiddenWindows, pid),
            id => this._matches({appId: id, wmClass: id}));
    }

    disable() {
        if (!this._settings)
            return;

        this._service.destroy();
        this._service = null;

        for (const window of this._trackedWindows) {
            window.disconnectObject(this);
            if (this._hiddenWindows.has(window))
                this._setHidden(window, false);
        }

        this._settings.disconnectObject(this);
        this._tracker.disconnectObject(this);
        global.display.disconnectObject(this);

        this._settings = null;
        this._tracker = null;
        this._trackedWindows = null;
        this._hiddenWindows = null;
        this._matches = null;
    }

    _updateMatcher() {
        this._matches = createMatcher(this._settings.get_strv('hidden-apps'));
    }

    _trackWindow(window) {
        if (this._trackedWindows.has(window))
            return;

        this._trackedWindows.add(window);
        // Stop at "unmanaging", before the window tracker forgets the window's
        // app: syncing after that could show a closing window in a share.
        window.connectObject(
            'notify::wm-class', () => this._syncWindow(window),
            'unmanaging', () => this._untrackWindow(window),
            this);
        this._syncWindow(window);
    }

    _untrackWindow(window) {
        window.disconnectObject(this);
        this._trackedWindows.delete(window);
        this._hiddenWindows.delete(window);
    }

    _syncAllWindows() {
        for (const window of this._trackedWindows)
            this._syncWindow(window);
    }

    _syncWindow(window) {
        const app = this._tracker.get_window_app(window);
        const hidden = this._matches({
            appId: app?.get_id() ?? null,
            wmClass: window.get_wm_class(),
        });

        if (hidden !== this._hiddenWindows.has(window))
            this._setHidden(window, hidden);
    }

    // Mutter applies a window's capture exclusion to its transient windows
    // too, so showing a window can show a listed window that is its dialog.
    _rehideTransients() {
        for (const window of this._hiddenWindows) {
            if (window.get_capture_exclusion() === Clutter.CaptureExclusion.NONE)
                window.set_capture_exclusion(Clutter.CaptureExclusion.HIDDEN);
        }
    }

    _setHidden(window, hidden) {
        if (hidden) {
            window.set_capture_exclusion(Clutter.CaptureExclusion.HIDDEN);
            window.hide_from_window_list();
            this._hiddenWindows.add(window);
        } else {
            window.set_capture_exclusion(Clutter.CaptureExclusion.NONE);
            window.show_in_window_list();
            this._hiddenWindows.delete(window);
            this._rehideTransients();
        }

        console.log(`${this.metadata.name}: ${hidden ? 'hiding' : 'showing'} a window of ${window.get_wm_class()}`);
    }
}
