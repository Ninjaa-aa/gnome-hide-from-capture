// SPDX-License-Identifier: GPL-2.0-or-later

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';

import {PrivatePrompt} from './prompt.js';

export const OBJECT_PATH = '/io/github/ninjaa_aa/HideFromCapture';
export const VERSION = 2;

const INTERFACE = `<node>
  <interface name="io.github.ninjaa_aa.HideFromCapture1">
    <method name="Version">
      <arg type="u" direction="out" name="version"/>
    </method>
    <method name="Hides">
      <arg type="s" direction="in" name="id"/>
      <arg type="b" direction="out" name="hidden"/>
    </method>
    <method name="Prompt">
      <arg type="s" direction="in" name="title"/>
      <arg type="s" direction="in" name="placeholder"/>
      <arg type="b" direction="out" name="answered"/>
      <arg type="s" direction="out" name="text"/>
    </method>
  </interface>
</node>`;

const MAX_LABEL = 200;

/**
 * The extension's D-Bus service on GNOME Shell's own connection (bus name
 * org.gnome.Shell). Hides tells an app whether its windows will be hidden.
 * Prompt is only for processes that own a window the extension hides, so
 * another app can't use the box to read typing.
 */
export class Service {
    /**
     * @param {(pid: number) => boolean} ownsHiddenWindow - whether a process
     *   owns a window the extension hides
     * @param {(id: string) => boolean} hidesId - whether windows with this
     *   app id or WM class are on the hidden list
     */
    constructor(ownsHiddenWindow, hidesId) {
        this._ownsHiddenWindow = ownsHiddenWindow;
        this._hidesId = hidesId;
        this._prompt = null;
        this._dbus = Gio.DBusExportedObject.wrapJSObject(INTERFACE, this);
        this._dbus.export(Gio.DBus.session, OBJECT_PATH);
        // The box must never stay above the lock screen.
        Main.sessionMode.connectObject('updated', () => {
            if (Main.sessionMode.isLocked)
                this._prompt?.cancel();
        }, this);
    }

    destroy() {
        Main.sessionMode.disconnectObject(this);
        this._prompt?.cancel();
        this._dbus.unexport();
    }

    Version() {
        return VERSION;
    }

    Hides(id) {
        return this._hidesId(id.slice(0, MAX_LABEL));
    }

    async PromptAsync([title, placeholder], invocation) {
        try {
            const pid = await callerPid(invocation.get_sender());
            if (!this._ownsHiddenWindow(pid))
                throw new Error('only an app whose windows are hidden from capture may open the prompt');
            if (this._prompt)
                throw new Error('a prompt is already open');
            if (Main.sessionMode.isLocked)
                throw new Error('the screen is locked');

            const text = await new Promise(resolve => {
                this._prompt = new PrivatePrompt(
                    title.slice(0, MAX_LABEL), placeholder.slice(0, MAX_LABEL), resolve);
            });
            this._prompt = null;
            invocation.return_value(new GLib.Variant('(bs)', [text !== null, text ?? '']));
        } catch (e) {
            invocation.return_error_literal(Gio.DBusError, Gio.DBusError.ACCESS_DENIED, e.message);
        }
    }
}

function callerPid(sender) {
    return new Promise((resolve, reject) => {
        Gio.DBus.session.call(
            'org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus',
            'GetConnectionUnixProcessID', new GLib.Variant('(s)', [sender]),
            new GLib.VariantType('(u)'), Gio.DBusCallFlags.NONE, -1, null,
            (connection, result) => {
                try {
                    resolve(connection.call_finish(result).deepUnpack()[0]);
                } catch (e) {
                    reject(e);
                }
            });
    });
}
