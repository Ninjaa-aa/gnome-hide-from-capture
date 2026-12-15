#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Starts a headless GNOME Shell with the extension and runs check.py in it.
# Runs inside the session container; see run.sh.
#
# Usage: in-session.sh patched|stock
set -euo pipefail

# shellcheck source=scripts/lib.sh
source /src/scripts/lib.sh

readonly UUID="${EXTENSION_UUID}"
readonly PROBE_APP="org.example.HfcProbe"
readonly X11_PROBE_CLASS="hfc-x11-probe"
readonly EXT_DIR="${HOME}/.local/share/gnome-shell/extensions/${UUID}"

shell_eval() {
    gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
        --method org.gnome.Shell.Eval "$1"
}

# Waits until a GNOME Shell expression gives the expected Eval reply.
# Usage: wait_for <description> <expression> <reply>
wait_for() {
    local _

    for _ in $(seq 100); do
        [[ "$(shell_eval "$2" 2> /dev/null)" == "$3" ]] && return
        sleep 0.3
    done
    fail "timed out waiting for $1"
}

wait_for_extension() {
    # ExtensionState.ACTIVE is 1.
    wait_for "the extension to start" "Main.extensionManager.lookup('${UUID}')?.state" "(true, '1')"
}

fail() {
    echo "in-session.sh: $1; GNOME Shell log:" >&2
    cat "${XDG_RUNTIME_DIR}/shell.log" >&2
    exit 1
}

in_dbus() {
    local mode="$1"
    local status=0
    local pids=()

    gsettings set org.gnome.shell enabled-extensions "['${UUID}']"
    # A plain, bright background, so a window drawn as a black box would show.
    gsettings set org.gnome.desktop.background picture-uri ''
    gsettings set org.gnome.desktop.background picture-uri-dark ''
    gsettings set org.gnome.desktop.background picture-options none
    gsettings set org.gnome.desktop.background primary-color '#3465a4'
    gsettings set org.gnome.desktop.background color-shading-type solid
    # Notification banners would differ between the compared frames.
    gsettings set org.gnome.desktop.notifications show-banners false
    GSETTINGS_SCHEMA_DIR="${EXT_DIR}/schemas" \
        gsettings set org.gnome.shell.extensions.hide-from-capture hidden-apps "['${PROBE_APP}', '${X11_PROBE_CLASS}']"

    pipewire > /dev/null 2>&1 &
    wireplumber > /dev/null 2>&1 &
    gnome-shell --headless --unsafe-mode --virtual-monitor 1280x800 \
        > "${XDG_RUNTIME_DIR}/shell.log" 2>&1 &

    gdbus wait --session --timeout 60 org.gnome.Shell || fail "GNOME Shell did not start"
    wait_for_extension
    # GNOME Shell opens the overview at the end of its startup; the checks
    # need the desktop.
    wait_for "GNOME Shell to finish starting" "Main.layoutManager._startingUp" "(true, 'false')"
    shell_eval "Main.overview.hide()" > /dev/null || fail "could not close the overview"
    wait_for "the overview to close" "Main.overview.visible || Main.overview.animationInProgress" "(true, 'false')"

    python3 /src/tests/session/check.py "${mode}" || status=$?
    mapfile -t pids < <(jobs -p)
    kill "${pids[@]}" 2> /dev/null || true
    [[ "${status}" -eq 0 ]] || fail "check.py failed"
}

main() {
    local mode="${1:-}"

    [[ "${mode}" == patched || "${mode}" == stock ]] || {
        echo "usage: ${0##*/} patched|stock" >&2
        exit 2
    }

    if [[ "${2:-}" == --in-dbus ]]; then
        in_dbus "${mode}"
        return
    fi

    XDG_RUNTIME_DIR="$(mktemp -d)"
    export XDG_RUNTIME_DIR
    # Install the extension the way install-extension.sh does, so a module
    # missing from the packed zip fails these checks.
    pack_extension "${XDG_RUNTIME_DIR}/pack"
    gnome-extensions install --force -- "${XDG_RUNTIME_DIR}/pack/${UUID}.shell-extension.zip"
    glib-compile-schemas --strict -- "${EXT_DIR}/schemas"

    # check.py reads the extension's UUID from the environment.
    export EXTENSION_UUID
    exec dbus-run-session -- "$0" "${mode}" --in-dbus
}

main "$@"
