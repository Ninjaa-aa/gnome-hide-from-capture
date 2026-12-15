#!/usr/bin/env bash
# Runs a command in the build container as the host user whose IDs are in
# HOST_UID and HOST_GID, so files written to bind-mounted folders keep the
# host user's ownership. Mutter's test suite starts a D-Bus daemon, which
# fails for a user without an account, so one is created for new IDs.
#
# Usage, as root in the container: HOST_UID=… HOST_GID=… as-host-user.sh <command>…
set -euo pipefail

: "${HOST_UID:?set HOST_UID to the host user ID (id -u)}"
: "${HOST_GID:?set HOST_GID to the host group ID (id -g)}"

getent group "${HOST_GID}" > /dev/null || groupadd --gid "${HOST_GID}" host
getent passwd "${HOST_UID}" > /dev/null ||
    useradd --uid "${HOST_UID}" --gid "${HOST_GID}" --no-create-home --home-dir /tmp host

exec setpriv --reuid "${HOST_UID}" --regid "${HOST_GID}" --clear-groups \
    env HOME=/tmp "$@"
