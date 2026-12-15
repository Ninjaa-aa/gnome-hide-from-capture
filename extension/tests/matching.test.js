// SPDX-License-Identifier: GPL-2.0-or-later
//
// Unit tests for matching.js. Run with: gjs -m extension/tests/matching.test.js

import System from 'system';

import {createMatcher, normalizeId, ownsWindow} from '../hide-from-capture@ninjaa-aa.github.io/matching.js';

let failures = 0;

function check(name, actual, expected) {
    if (actual === expected)
        return;

    failures++;
    printerr(`FAIL ${name}: expected ${expected}, got ${actual}`);
}

check('normalize trims space', normalizeId('  presenter-assist '), 'presenter-assist');
check('normalize drops .desktop', normalizeId('presenter-assist.desktop'), 'presenter-assist');
check('normalize lowers case', normalizeId('Presenter-Assist'), 'presenter-assist');
check('normalize keeps inner .desktop', normalizeId('a.desktop.b'), 'a.desktop.b');

const matches = createMatcher(['presenter-assist.desktop', 'Notes', '', '   ']);

check('app id with .desktop', matches({appId: 'presenter-assist.desktop', wmClass: null}), true);
check('app id without .desktop', matches({appId: 'presenter-assist', wmClass: null}), true);
check('WM class, other case', matches({appId: null, wmClass: 'notes'}), true);
check('WM class only matches when app id does not',
    matches({appId: 'org.gnome.TextEditor.desktop', wmClass: 'Notes'}), true);
check('other app', matches({appId: 'org.gnome.Nautilus.desktop', wmClass: 'org.gnome.Nautilus'}), false);
check('no ids', matches({appId: null, wmClass: null}), false);
check('empty ids', matches({appId: '', wmClass: ''}), false);
check('prefix is not a match', matches({appId: 'presenter', wmClass: 'presenter-assist-2'}), false);
check('window-backed app id', matches({appId: 'window:42', wmClass: null}), false);

check('empty list matches nothing',
    createMatcher([])({appId: 'presenter-assist', wmClass: 'presenter-assist'}), false);
check('blank entries match nothing',
    createMatcher(['', ' '])({appId: '', wmClass: ' '}), false);

const win = pid => ({get_pid: () => pid});

check('owner of a hidden window', ownsWindow([win(10), win(42)], 42), true);
check('process without a hidden window', ownsWindow([win(10)], 42), false);
check('no hidden windows', ownsWindow([], 42), false);
check('unknown pid is never an owner', ownsWindow([win(0)], 0), false);
check('works on a set', ownsWindow(new Set([win(7)]), 7), true);

if (failures > 0) {
    printerr(`${failures} check(s) failed`);
    System.exit(1);
}

print('All matching checks passed');
