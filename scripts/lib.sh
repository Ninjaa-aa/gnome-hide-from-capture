# shellcheck shell=bash
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Shared settings and helpers for the scripts in this folder. Source it; do
# not run it.

# The settings are used by the scripts that source this file.
# shellcheck disable=SC2034

HFC_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
readonly HFC_ROOT

# The Ubuntu Mutter release the patches are built on, and the version of the
# patched build. A "+" suffix sorts above the Ubuntu version. When Ubuntu
# releases a newer Mutter, update STOCK_VERSION and rebuild.
readonly STOCK_VERSION="50.1-0ubuntu2.6"
readonly HFC_VERSION="${STOCK_VERSION}+hfc1"
readonly SOURCE_URL="https://git.launchpad.net/ubuntu/+source/mutter"
readonly SOURCE_TAG="import/${STOCK_VERSION}"

readonly MUTTER_SERIES="50.1"
readonly PATCH_DIR="${HFC_ROOT}/patches/mutter/${MUTTER_SERIES}"
readonly WORK_DIR="${HFC_ROOT}/work"
readonly SOURCE_DIR="${WORK_DIR}/mutter"
readonly DEB_DIR="${WORK_DIR}/debs"
readonly STOCK_DIR="${HFC_ROOT}/stock"
readonly EXTENSION_UUID="hide-from-capture@ninjaa-aa.github.io"
readonly EXTENSION_DIR="${HFC_ROOT}/extension/${EXTENSION_UUID}"
# Names of the stock packages that were installed when save-stock.sh ran.
readonly STOCK_LIST="${STOCK_DIR}/packages.txt"

# Packs the extension into <out_dir> as GNOME Shell installs it. Every module
# besides extension.js and prefs.js, which are always packed, is named as an
# extra source, so a new module can't be left out of the zip.
pack_extension() {
    local out_dir="$1"
    local module
    local sources=()

    for module in "${EXTENSION_DIR}"/*.js; do
        module="${module##*/}"
        [[ "${module}" == extension.js || "${module}" == prefs.js ]] ||
            sources+=("--extra-source=${module}")
    done
    mkdir -p -- "${out_dir}"
    gnome-extensions pack --force "${sources[@]}" --out-dir="${out_dir}" -- "${EXTENSION_DIR}"
}

log() {
    printf '%s: %s\n' "${0##*/}" "$*"
}

die() {
    printf '%s: error: %s\n' "${0##*/}" "$*" >&2
    exit 1
}

require_root() {
    [[ "${EUID}" -eq 0 ]] || die "run this with sudo"
}

require_not_root() {
    [[ "${EUID}" -ne 0 ]] || die "run this as your normal user, without sudo"
}

# Prints "<package> <version>" for each installed binary package built from
# the mutter source package.
installed_mutter_packages() {
    dpkg-query -W -f='${db:Status-Status} ${Package} ${Version} ${source:Package}\n' |
        awk '$1 == "installed" && $4 == "mutter" { print $2, $3 }'
}

# Prints the installed version of the mutter packages, or fails unless they
# all have the same version.
installed_mutter_version() {
    local versions

    versions="$(installed_mutter_packages | awk '{ print $2 }' | sort -u)"
    [[ -n "${versions}" ]] || die "no installed packages come from the mutter source package"
    [[ "${versions}" != *$'\n'* ]] || die "the mutter packages have different versions installed: ${versions//$'\n'/, }"
    printf '%s\n' "${versions}"
}

# Fails unless the installed mutter packages are the stock or the patched
# version this project builds.
require_known_mutter_version() {
    local version

    version="$(installed_mutter_version)"
    [[ "${version}" == "${STOCK_VERSION}" || "${version}" == "${HFC_VERSION}" ]] ||
        die "Mutter ${version} is installed, but this project is set up for ${STOCK_VERSION}; see \"Ubuntu updates\" in README.md"
}

# Prints the names listed in STOCK_LIST, after checking that the saved stock
# package exists for each of them. Call it as list="$(stock_packages)", not in
# a process substitution, so a failure stops the calling script.
stock_packages() {
    local package

    [[ -s "${STOCK_LIST}" ]] || die "no saved stock packages; run scripts/save-stock.sh first"
    while read -r package; do
        stock_deb "${package}" > /dev/null
        printf '%s\n' "${package}"
    done < "${STOCK_LIST}"
}

# Prints the path of the saved stock .deb for a package.
stock_deb() {
    deb_path "${STOCK_DIR}" "$1" "${STOCK_VERSION}"
}

# Prints the path of the patched .deb for a package.
patched_deb() {
    deb_path "${DEB_DIR}" "$1" "${HFC_VERSION}"
}

# Prints the path of the .deb for a package and version in a folder, or
# fails if there is not exactly one.
deb_path() {
    local dir="$1" package="$2" version="$3"
    local matches=()

    shopt -s nullglob
    matches=("${dir}/${package}_${version//:/%3a}_"*.deb)
    shopt -u nullglob

    [[ "${#matches[@]}" -eq 1 ]] ||
        die "expected one ${package} ${version} package in ${dir}, found ${#matches[@]}"
    printf '%s\n' "${matches[0]}"
}
