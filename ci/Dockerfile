# Build and test environment for the patched Mutter, on Ubuntu 26.04:
# Mutter's build dependencies plus the tools the scripts and the extension
# tests use. Used by CI and for local builds (see README.md).
FROM ubuntu:26.04 AS build

ARG DEBIAN_FRONTEND=noninteractive

RUN sed -i 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/ubuntu.sources \
    && apt-get update \
    && apt-get build-dep -y --no-install-recommends mutter \
    && apt-get install -y --no-install-recommends \
        ca-certificates dbus devscripts gjs git libgl1-mesa-dri quilt \
        shellcheck uncrustify xauth xvfb xwayland \
    && rm -rf /var/lib/apt/lists/*

# The base image's "ubuntu" user has UID 1000, matching most host users, so
# files written to bind-mounted folders keep the host user's ownership.
USER ubuntu
WORKDIR /home/ubuntu
