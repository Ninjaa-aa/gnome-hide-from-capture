// SPDX-License-Identifier: GPL-2.0-or-later

import Adw from 'gi://Adw';
import Gtk from 'gi://Gtk';

import {ExtensionPreferences} from 'resource:///org/gnome/Shell/Extensions/js/extensions/prefs.js';

import {normalizeId} from './matching.js';

const KEY = 'hidden-apps';

/**
 * Edits the list of apps to hide: one row per entry with a remove button,
 * and an entry row to add an app id or WM class.
 */
export default class HideFromCapturePreferences extends ExtensionPreferences {
    fillPreferencesWindow(window) {
        const settings = this.getSettings();
        const page = new Adw.PreferencesPage();
        const group = new Adw.PreferencesGroup({
            title: 'Apps to hide from screen shares',
            description: 'Enter an app id, such as presenter-assist.desktop, or a WM class. ' +
                'Windows of these apps are left out of screen shares and window lists.',
        });
        const addRow = new Adw.EntryRow({
            title: 'Add app id or WM class',
            show_apply_button: true,
        });
        let entryRows = [];

        const rebuild = () => {
            entryRows.forEach(row => group.remove(row));
            entryRows = settings.get_strv(KEY).map(entry => {
                const row = new Adw.ActionRow({title: entry, use_markup: false});
                const removeButton = new Gtk.Button({
                    icon_name: 'list-remove-symbolic',
                    tooltip_text: `Remove ${entry}`,
                    valign: Gtk.Align.CENTER,
                    css_classes: ['flat'],
                });
                removeButton.connect('clicked', () => {
                    settings.set_strv(KEY,
                        settings.get_strv(KEY).filter(other => other !== entry));
                });
                row.add_suffix(removeButton);
                group.add(row);
                return row;
            });
        };

        addRow.connect('apply', () => {
            const entry = addRow.get_text().trim();
            const entries = settings.get_strv(KEY);

            if (entry && !entries.some(other => normalizeId(other) === normalizeId(entry)))
                settings.set_strv(KEY, [...entries, entry]);
            addRow.set_text('');
        });

        group.add(addRow);
        page.add(group);
        window.add(page);

        const changedId = settings.connect(`changed::${KEY}`, rebuild);
        window.connect('close-request', () => {
            settings.disconnect(changedId);
            return false;
        });
        rebuild();
    }
}
