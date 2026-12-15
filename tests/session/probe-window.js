// SPDX-License-Identifier: GPL-2.0-or-later
//
// A solid red fullscreen window with the app id org.example.HfcProbe. The
// session test lists this app in the extension's settings and checks that
// screen casts leave the window out.

import Gtk from 'gi://Gtk?version=4.0';

const app = new Gtk.Application({application_id: 'org.example.HfcProbe'});

app.connect('activate', () => {
    const window = new Gtk.ApplicationWindow({application: app, title: 'HFC probe'});
    const provider = new Gtk.CssProvider();

    provider.load_from_string('window { background: #ff0000; }');
    Gtk.StyleContext.add_provider_for_display(window.get_display(), provider,
        Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
    window.fullscreen();
    window.present();
});

app.run([]);
