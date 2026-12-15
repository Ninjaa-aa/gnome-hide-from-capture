#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Reinstalls the stock Mutter packages saved by save-stock.sh and removes
# the hold on them. Works without a desktop, from a text console
# (Ctrl+Alt+F3). Run with sudo, then reboot or restart GDM.
#
# Usage: rollback.sh [--dry-run]
#   --dry-run  only show what apt would do; needs no sudo
set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

main() {
    local dry_run=false package list
    local packages=() debs=()

    case "${1:-}" in
        "") ;;
        --dry-run) dry_run=true ;;
        *) die "unknown option: $1 (usage: ${0##*/} [--dry-run])" ;;
    esac
    [[ "${dry_run}" == true ]] || require_root
    # Another Mutter version means Ubuntu or the user already replaced the
    # patched one; installing the saved packages would change its version.
    require_known_mutter_version

    list="$(stock_packages)"
    mapfile -t packages <<< "${list}"
    for package in "${packages[@]}"; do
        debs+=("$(stock_deb "${package}")")
    done

    if [[ "${dry_run}" == true ]]; then
        log "dry run: apt would do the following"
        apt-get install --simulate --allow-downgrades -- "${debs[@]}"
        log "dry run: would then run: apt-mark unhold ${packages[*]}"
        return
    fi

    log "reinstalling ${packages[*]} ${STOCK_VERSION}"
    apt-get install --allow-downgrades -- "${debs[@]}"
    apt-mark unhold -- "${packages[@]}"
    log "done; reboot, or run: sudo systemctl restart gdm"
}

main "$@"
