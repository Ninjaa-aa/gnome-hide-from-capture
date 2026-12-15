// SPDX-License-Identifier: GPL-2.0-or-later

const DESKTOP_SUFFIX = '.desktop';

/**
 * Returns an id in the form entries and window ids are compared in:
 * without surrounding space or a ".desktop" suffix, and in lower case.
 *
 * @param {string} id - an app id, WM class or hidden-apps entry
 * @returns {string} the normalized id
 */
export function normalizeId(id) {
    let normalized = id.trim().toLowerCase();

    if (normalized.endsWith(DESKTOP_SUFFIX))
        normalized = normalized.slice(0, -DESKTOP_SUFFIX.length);

    return normalized;
}

/**
 * Creates a matcher for the hidden-apps entries. A window matches when its
 * app id or its WM class equals an entry after normalization. Empty entries
 * match nothing.
 *
 * @param {string[]} entries - the hidden-apps setting
 * @returns {(ids: {appId: ?string, wmClass: ?string}) => boolean} the matcher
 */
export function createMatcher(entries) {
    const wanted = new Set(entries.map(normalizeId).filter(entry => entry));

    return ({appId, wmClass}) =>
        [appId, wmClass].some(id => id && wanted.has(normalizeId(id)));
}

/**
 * Whether one of `windows` belongs to process `pid`.
 *
 * @param {Iterable<{get_pid: () => number}>} windows - the windows to look at
 * @param {number} pid - a process id
 * @returns {boolean} whether the process owns one of them
 */
export function ownsWindow(windows, pid) {
    return pid > 0 && [...windows].some(window => window.get_pid() === pid);
}
