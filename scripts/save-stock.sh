#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Downloads Ubuntu's Mutter packages of STOCK_VERSION to stock/, for the
# packages that are installed, so rollback.sh can reinstall them later, also
# without network access. Run as your normal user before installing the
# patched packages, with Mutter STOCK_VERSION installed. Ubuntu's archive only
# offers the newest update, so run it before Ubuntu releases a newer one.
set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

main() {
    local package list
    local packages=()

    require_not_root
    require_known_mutter_version

    list="$(installed_mutter_packages)"
    mapfile -t packages < <(awk '{ print $1 }' <<< "${list}")

    mkdir -p -- "${STOCK_DIR}"
    log "downloading ${packages[*]} ${STOCK_VERSION} to ${STOCK_DIR}"
    (cd -- "${STOCK_DIR}" && apt-get download "${packages[@]/%/=${STOCK_VERSION}}")

    for package in "${packages[@]}"; do
        stock_deb "${package}" > /dev/null
    done
    printf '%s\n' "${packages[@]}" > "${STOCK_LIST}"
    log "saved ${#packages[@]} packages; keep ${STOCK_DIR} until you have rolled back"
}

main "$@"
