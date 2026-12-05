#!/usr/bin/env bash
# Collect the newest build into build/release/ for a GitHub release: the ISO split into
# equal parts under GitHub's 2 GiB asset limit, the [greenleaf] repo (packages and
# database), SHA256SUMS and notes.md.
#
# Usage: tools/make-release.sh             assemble build/release/
#        tools/make-release.sh --publish   also publish it as the latest GitHub release
#                                          (needs gh with access to the repo)
#
# The release tag is the ISO's date (2026.12.04), or 2026.12.04-2 and so on if that tag
# already exists. Environment: GREENLEAF_TARGET (commit to tag; default: HEAD),
# GREENLEAF_RELEASE_DIR (default: build/release).
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
build=$root/build
repo=$build/repo/x86_64
out=${GREENLEAF_RELEASE_DIR:-$build/release}
publish=0
[[ ${1:-} == --publish ]] && publish=1

die() { printf 'error: %s\n' "$*" >&2; exit 1; }

iso=$(ls -1t "$build"/out/greenleaf-*-x86_64.iso 2>/dev/null | head -n1)
[[ -n $iso ]] || die "no ISO in build/out: run tools/build-iso.sh first"
[[ -f $repo/greenleaf.db ]] || die "no repo in build/repo: run tools/build-repo.sh first"
iso_name=${iso##*/}
version=${iso_name#greenleaf-}
version=${version%-x86_64.iso}

rm -rf "$out"
mkdir -p "$out"

# ISO parts: as few as possible, each under GitHub's 2 GiB limit
size=$(stat -c %s "$iso")
limit=$((2000 * 1024 * 1024))
parts=$(( (size + limit - 1) / limit ))
split -n "$parts" -d -a 1 "$iso" "$out/$iso_name.part"

# The [greenleaf] repo (cp -L: greenleaf.db and .files are symlinks)
cp -L "$repo"/*.pkg.tar.zst "$repo"/greenleaf.db "$repo"/greenleaf.db.tar.zst \
    "$repo"/greenleaf.files "$repo"/greenleaf.files.tar.zst "$out/"

iso_sum=$(sha256sum "$iso" | cut -d' ' -f1)
{
    printf '%s  %s\n' "$iso_sum" "$iso_name"
    (cd "$out" && sha256sum "$iso_name".part* ./*.pkg.tar.zst | sed 's|  \./|  |')
} > "$out/SHA256SUMS"

# Package versions for the notes, read from the packages themselves
pkg_version() {
    local f
    f=$(ls -1 "$repo/$1"-[0-9r]*.pkg.tar.zst 2>/dev/null | head -n1)
    [[ -n $f ]] || return 0
    bsdtar -xOf "$f" .PKGINFO | awk '$1 == "pkgver" { print $3 }'
}
local_list=() aur_list=()
for d in "$root"/packages/*/; do
    n=$(basename "$d")
    v=$(pkg_version "$n")
    [[ -n $v ]] && local_list+=("\`$n\` $v")
done
while read -r n _; do
    v=$(pkg_version "$n")
    [[ -n $v ]] && aur_list+=("\`$n\` ${v%-*}")
done < <(grep -vE '^\s*(#|$)' "$root/packages/aur.list")
join() { local IFS=,; local s="$*"; printf '%s' "${s//,/, }"; }

part_names=$(cd "$out" && ls -1 "$iso_name".part* | tr '\n' ' ')
cat > "$out/notes.md" <<EOF
### ISO

The ISO ($(awk -v s="$size" 'BEGIN { printf "%.1f", s / 1e9 }') GB) is split in $parts because of GitHub's 2 GiB limit per file:

\`\`\`bash
cat ${part_names% } > greenleaf.iso
sha256sum greenleaf.iso   # $iso_sum
\`\`\`

Boot it and the installer opens: offline (copy the live system) or online (download the newest packages), with optional LUKS encryption. See the README.

### Packages

$(join "${local_list[@]}"), plus AUR builds: $(join "${aur_list[@]}").

\`greenleaf.db\` makes this release usable as an (unsigned) pacman repo; see the README.
EOF
echo "Release files: $out"

[[ $publish -eq 1 ]] || exit 0

command -v gh >/dev/null || die "publishing needs gh (github-cli)"
tag=$version
n=1
while gh release view "$tag" >/dev/null 2>&1; do
    n=$((n + 1))
    tag=$version-$n
done
target=${GREENLEAF_TARGET:-$(git -C "$root" rev-parse HEAD)}
mapfile -t assets < <(find "$out" -maxdepth 1 -type f ! -name notes.md | sort)
gh release create "$tag" --target "$target" --title "Greenleaf $tag" \
    --notes-file "$out/notes.md" --latest "${assets[@]}"
echo "Published release $tag"
