#!/usr/bin/env bash
# What .github/workflows/build.yml runs inside a privileged archlinux:base-devel container,
# as root, with build/ on the runner's large disk: build the [greenleaf] repo and the ISO,
# then publish them as a release (GH_TOKEN, GH_REPO and GREENLEAF_TARGET come from the
# workflow).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

pacman-key --init
pacman-key --populate archlinux
pacman -Syu --noconfirm --needed archiso git github-cli

# makepkg won't run as root: build as a plain user allowed to install build dependencies.
id builder >/dev/null 2>&1 || useradd -m builder
echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
chown -R builder: .
# Rust builds run 2 compile jobs at a time, not one per core: each can need several GB.
sudo -u builder env CI=1 MAKEFLAGS="-j$(nproc)" CARGO_BUILD_JOBS=2 tools/build-repo.sh

tools/build-iso.sh
tools/make-release.sh --publish
