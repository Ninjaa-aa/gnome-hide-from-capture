#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Packs the GNOME Shell extension with its compiled settings schema and
# installs it for the current user. GNOME Shell on Wayland only picks up a
# newly installed extension after you log out and back in.
set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

main() {
    local out_dir="${WORK_DIR}/extension"

    require_not_root
    mkdir -p -- "${out_dir}"
    gnome-extensions pack --force --extra-source=matching.js \
        --out-dir="${out_dir}" -- "${EXTENSION_DIR}"
    gnome-extensions install --force -- "${out_dir}/${EXTENSION_UUID}.shell-extension.zip"
    log "installed; log out and back in, then run: gnome-extensions enable ${EXTENSION_UUID}"
}

main "$@"
