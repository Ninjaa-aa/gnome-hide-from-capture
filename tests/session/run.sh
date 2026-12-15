#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Runs the end-to-end checks (check.py) in a headless GNOME Shell session in
# a container, so nothing on the host changes.
#
# Usage: tests/session/run.sh patched|stock
#   patched: installs the packages from work/debs (scripts/build.sh) in the
#            container first.
#   stock:   uses Ubuntu's Mutter as the container image has it.
#
# Needs Docker and the session image:
#   docker build --target session -t hfc-session:26.04 ci/
set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../../scripts/lib.sh"

readonly IMAGE="${HFC_SESSION_IMAGE:-hfc-session:26.04}"

main() {
    local mode="${1:-}"
    local install=":"

    case "${mode}" in
        patched)
            [[ -d "${DEB_DIR}" ]] || die "no packages in ${DEB_DIR}; run scripts/build.sh first"
            # The runtime packages GNOME Shell uses, as on a desktop.
            install="dpkg -i /src/work/debs/{gir1.2-mutter-18,libmutter-18-0,mutter-common,mutter-common-bin}_*.deb > /dev/null"
            ;;
        stock) ;;
        *) die "usage: ${0##*/} patched|stock" ;;
    esac

    docker run --rm --user root --volume "${HFC_ROOT}:/src:ro" "${IMAGE}" \
        bash -c "set -euo pipefail; ${install}
            # GNOME Shell connects to the system bus at startup. There is no
            # logind in a container; without the seats folder that installing
            # systemd left, GNOME Shell uses its stand-in login manager.
            mkdir -p /run/dbus && dbus-daemon --system --fork
            rm -rf /run/systemd/seats
            exec runuser -u ubuntu -- /src/tests/session/in-session.sh ${mode}"
}

main "$@"
