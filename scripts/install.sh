#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Installs the patched Mutter packages from work/debs in place of the stock
# packages that save-stock.sh saved, and holds them so Ubuntu updates do not
# replace them. Run with sudo. Log out and back in afterwards.
set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

main() {
    local package list
    local packages=() debs=()

    require_root
    require_known_mutter_version

    # stock_packages fails unless every package has a saved stock copy, so a
    # rollback is possible before anything changes.
    list="$(stock_packages)"
    mapfile -t packages <<< "${list}"
    for package in "${packages[@]}"; do
        debs+=("$(patched_deb "${package}")")
    done

    log "installing ${packages[*]} ${HFC_VERSION}"
    apt-get install -- "${debs[@]}"
    apt-mark hold -- "${packages[@]}"
    log "done; log out and back in to start the patched Mutter"
    log "to go back to stock packages, run: sudo scripts/rollback.sh"
}

main "$@"
