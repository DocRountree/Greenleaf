#!/usr/bin/env bash
# Build Greenleaf's own packages and the AUR packages in packages/aur.list into a local
# pacman repo at build/repo/x86_64 (database: greenleaf.db).
#
# Usage: tools/build-repo.sh                  build everything
#        tools/build-repo.sh NAME...          build only these packages (local or AUR)
#        tools/build-repo.sh --review [NAME...]
#                                             only review AUR changes: show each PKGBUILD diff
#                                             since the commit in aur.list and, if you accept,
#                                             record the new commit there (no building)
#
# AUR packages are built at the commit recorded in packages/aur.list. Run interactively, a
# newer AUR commit is shown for review first; with CI set or no terminal (GitHub Actions),
# the recorded commit is built without asking.
#
# Run as your normal user. makepkg asks for sudo when it needs to install build dependencies.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
build=$root/build
repo=$build/repo/x86_64
db=$repo/greenleaf.db.tar.zst
aur_list=$root/packages/aur.list
export PKGDEST=$build/pkgdest SRCDEST=$build/sources BUILDDIR=$build/work

local_pkgs=(dmenu-greenleaf st-greenleaf dwm-greenleaf dwmblocks-greenleaf greenleaf-base)
aur_pkgs=()
declare -A aur_pin=()
while read -r name commit _; do
    aur_pkgs+=("$name")
    aur_pin[$name]=${commit:-}
done < <(grep -vE '^\s*(#|$)' "$aur_list")

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
say() { printf '\n==> %s\n' "$*"; }

review_only=0
if [[ ${1:-} == --review ]]; then review_only=1; shift; fi
interactive=0
if [[ -t 0 && -z ${CI:-} ]]; then interactive=1; fi
[[ $review_only -eq 0 || $interactive -eq 1 ]] || die "--review needs a terminal"
noconfirm=()
[[ $interactive -eq 1 ]] || noconfirm=(--noconfirm)

[[ $EUID -ne 0 ]] || die "run as your normal user, not root"
for cmd in git makepkg repo-add; do
    command -v "$cmd" >/dev/null || die "missing '$cmd' (install base-devel and git)"
done
mkdir -p "$repo" "$PKGDEST" "$SRCDEST" "$BUILDDIR" "$build/aur"

wanted=("$@")
is_wanted() { [[ ${#wanted[@]} -eq 0 ]] || printf '%s\n' "${wanted[@]}" | grep -qxF "$1"; }

add_to_repo() {
    local pkgs=()
    mapfile -t pkgs < <(find "$PKGDEST" -maxdepth 1 -name '*.pkg.tar.zst' ! -name '*-debug-*')
    [[ ${#pkgs[@]} -gt 0 ]] || return 0
    mv -f -- "${pkgs[@]}" "$repo/"
    find "$PKGDEST" -maxdepth 1 -name '*-debug-*.pkg.tar.zst' -delete
    (cd "$repo" && repo-add --new --remove "$db" "${pkgs[@]##*/}")
}

build_local() {
    local name=$1 dir=$root/packages/$1 fields need=()
    say "Building $name"
    if [[ $name == greenleaf-base ]]; then
        rm -rf "$dir/wallpapers"
        mkdir -p "$dir/wallpapers"
        find "$root/wallpapers" -maxdepth 1 -type f ! -name 'README.md' -exec cp -t "$dir/wallpapers" {} +
    fi
    if grep -q "^depends=.*-greenleaf'" "$dir/PKGBUILD"; then
        # Depends on other Greenleaf packages, which live in our repo, not the system's, so
        # pacman can't resolve them: install the rest of what the build needs ourselves
        # (libraries it compiles against; for arch=any packages only the build tools).
        fields='makedepends'
        grep -q "^arch=('any')" "$dir/PKGBUILD" || fields='makedepends|depends'
        mapfile -t need < <(cd "$dir" && makepkg --printsrcinfo \
            | awk -v f="^($fields)\$" '$1 ~ f { print $3 }' | grep -v -- '-greenleaf$' \
            | xargs -r pacman -T | sed 's/[<>=].*//' || true)
        if [[ ${#need[@]} -gt 0 ]]; then
            sudo pacman -S --needed --asdeps "${noconfirm[@]}" "${need[@]}"
        fi
        (cd "$dir" && makepkg --nodeps --cleanbuild --clean --force)
    else
        (cd "$dir" && makepkg --syncdeps --cleanbuild --clean --force --needed "${noconfirm[@]}")
    fi
    add_to_repo
}

set_pin() {  # record a reviewed AUR commit in packages/aur.list, keeping the layout
    local tmp
    tmp=$(mktemp)
    awk -v n="$1" -v c="$2" '$1 == n && $1 !~ /^#/ { printf "%-11s %s\n", n, c; next } { print }' \
        "$aur_list" > "$tmp"
    cat "$tmp" > "$aur_list"
    rm -f "$tmp"
}

build_aur() {
    local name=$1 dir=$build/aur/$1 pin=${aur_pin[$1]} latest answer
    say "AUR: $name"
    if [[ ! -d $dir/.git ]]; then
        git clone --quiet "https://aur.archlinux.org/$name.git" "$dir"
    fi
    git -C "$dir" fetch --quiet origin
    latest=$(git -C "$dir" rev-parse origin/master)
    if [[ $latest != "$pin" ]]; then
        if [[ $interactive -eq 1 ]]; then
            if [[ -n $pin ]]; then
                git -C "$dir" --no-pager diff "$pin" "$latest"
            else
                git -C "$dir" --no-pager show "$latest:PKGBUILD"
            fi
            read -r -p "Review the PKGBUILD above. Use this version of $name? [y/N] " answer
            if [[ $answer == [yY]* ]]; then
                pin=$latest
                set_pin "$name" "$pin"
                echo "Recorded in packages/aur.list: commit and push it to rebuild and publish."
            elif [[ -n $pin ]]; then
                echo "Keeping the reviewed commit ${pin:0:10}."
            else
                echo "Skipped $name."
                return 0
            fi
        else
            [[ -n $pin ]] || die "$name has no reviewed commit in packages/aur.list"
            echo "note: $name has unreviewed AUR changes (${pin:0:10} -> ${latest:0:10}); building the reviewed commit"
        fi
    fi
    [[ $review_only -eq 0 ]] || return 0
    git -C "$dir" -c advice.detachedHead=false checkout --quiet --force --detach "$pin"
    (cd "$dir" && makepkg --syncdeps --cleanbuild --clean --force --needed "${noconfirm[@]}")
    add_to_repo
}

if [[ $review_only -eq 0 ]]; then
    for p in "${local_pkgs[@]}"; do is_wanted "$p" && build_local "$p"; done
fi
for p in "${aur_pkgs[@]}"; do is_wanted "$p" && build_aur "$p"; done
[[ $review_only -eq 0 ]] || exit 0

say "Repo ready: $repo"
ls -1 "$repo"/*.pkg.tar.zst 2>/dev/null | sed 's|.*/|  |'
