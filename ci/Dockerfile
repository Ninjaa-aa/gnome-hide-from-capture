# Build and test environments for the patched Mutter, on Ubuntu 26.04.
# Used by CI and for local builds (see README.md).
#
# build:   Mutter's build dependencies plus the tools the scripts and the
#          extension tests use.
# session: build plus GNOME Shell, PipeWire and GStreamer, to run the patched
#          Mutter in a headless GNOME Shell session for end-to-end tests.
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

FROM build AS session

USER root
# A stalled mirror connection times out and is retried instead of hanging.
RUN printf 'Acquire::Retries "5";\nAcquire::http::Timeout "30";\n' > /etc/apt/apt.conf.d/80-retries \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        gir1.2-gst-plugins-base-1.0 gir1.2-gstreamer-1.0 gir1.2-gtk-4.0 \
        gnome-shell gstreamer1.0-pipewire gstreamer1.0-plugins-base \
        gstreamer1.0-plugins-good pipewire wireplumber python3-gi \
    && rm -rf /var/lib/apt/lists/*

USER ubuntu
