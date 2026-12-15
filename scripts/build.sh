#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Builds Ubuntu's Mutter packages with the patches in patches/mutter/50.1.
# Fetches Ubuntu's source into work/mutter, applies Ubuntu's patch series and
# then this project's patches, gives the build the local version HFC_VERSION
# and builds the binary packages into work/debs. Mutter's test suite runs as
# part of the build; set DEB_BUILD_OPTIONS=nocheck to skip it.
#
# Needs Mutter's build dependencies: run it in the container from
# ci/Dockerfile (see README.md), or install them with
# "sudo apt-get build-dep mutter".
set -euo pipefail

# shellcheck source=scripts/lib.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

fetch_source() {
    if [[ ! -d "${SOURCE_DIR}/.git" ]]; then
        log "fetching ${SOURCE_TAG} from ${SOURCE_URL}"
        git clone --quiet --depth 1 --branch "${SOURCE_TAG}" -- "${SOURCE_URL}" "${SOURCE_DIR}"
    elif ! git -C "${SOURCE_DIR}" rev-parse --quiet --verify "refs/tags/${SOURCE_TAG}" > /dev/null; then
        # STOCK_VERSION changed since the last build.
        log "fetching ${SOURCE_TAG} from ${SOURCE_URL}"
        git -C "${SOURCE_DIR}" fetch --quiet --depth 1 origin tag "${SOURCE_TAG}"
    fi

    # Start from the pristine tag, whatever an earlier build left behind.
    git -C "${SOURCE_DIR}" checkout --quiet --force "${SOURCE_TAG}"
    git -C "${SOURCE_DIR}" clean --quiet -fdx
}

apply_patches() {
    local patch
    local patches=("${PATCH_DIR}"/*.patch)

    [[ -e "${patches[0]}" ]] || die "no patches in ${PATCH_DIR}"
    (cd -- "${SOURCE_DIR}" && dpkg-source --before-build .)
    for patch in "${patches[@]}"; do
        log "applying ${patch##*/}"
        # git apply, as quilt cannot apply the binary test reference images.
        git -C "${SOURCE_DIR}" apply -- "${patch}"
    done
}

set_version() {
    local version

    (cd -- "${SOURCE_DIR}" &&
        DEBFULLNAME="gnome-hide-from-capture" DEBEMAIL="hfc@localhost" \
            dch --local "+hfc" --distribution UNRELEASED \
            "Add the capture exclusion patches from gnome-hide-from-capture.")
    version="$(cd -- "${SOURCE_DIR}" && dpkg-parsechangelog --show-field Version)"
    [[ "${version}" == "${HFC_VERSION}" ]] ||
        die "the build got version ${version}, expected ${HFC_VERSION}"
}

build_packages() {
    local jobs

    jobs="$(nproc)"
    rm -rf -- "${DEB_DIR}"
    rm -f -- "${WORK_DIR}"/*.deb "${WORK_DIR}"/*.ddeb "${WORK_DIR}"/*.buildinfo "${WORK_DIR}"/*.changes
    log "building ${HFC_VERSION} with ${jobs} jobs"
    # The patches add public functions. debian/rules exports
    # DPKG_GENSYMBOLS_CHECK_LEVEL=4, which fails on any symbol missing from
    # debian/*.symbols; level 1 still fails on removed symbols but accepts new
    # ones, which get the patched version in the package's symbols file. A
    # variable in MAKEFLAGS overrides the one in debian/rules.
    (cd -- "${SOURCE_DIR}" &&
        DEB_BUILD_OPTIONS="${DEB_BUILD_OPTIONS:-} parallel=${jobs}" \
            MAKEFLAGS="${MAKEFLAGS:-} DPKG_GENSYMBOLS_CHECK_LEVEL=1" \
            dpkg-buildpackage -b -uc -us)
    mkdir -p -- "${DEB_DIR}"
    mv -- "${WORK_DIR}"/*.deb "${DEB_DIR}/"
}

main() {
    local tool

    require_not_root
    for tool in git dpkg-source dch dpkg-buildpackage; do
        command -v "${tool}" > /dev/null || die "${tool} is missing; see README.md for the build requirements"
    done

    mkdir -p -- "${WORK_DIR}"
    fetch_source
    apply_patches
    set_version
    build_packages
    log "packages are in ${DEB_DIR}"
}

main "$@"
