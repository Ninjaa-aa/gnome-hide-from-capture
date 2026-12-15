#!/bin/sh
# Runs "apt-get update" and then "apt-get <arguments>", up to three times.
# A mirror can briefly list a package version it has already replaced,
# which fails the install with a 404; each retry fetches a fresh package
# index first.
set -eu

for attempt in 1 2 3; do
    if apt-get update && apt-get "$@"; then
        exit 0
    fi
    if [ "$attempt" -lt 3 ]; then
        echo "apt-retry: attempt $attempt failed; trying again in 30 s" >&2
        sleep 30
    fi
done
exit 1
