#!/usr/bin/env bash
# Compare each AUR package's newest commit with the reviewed one in packages/aur.list.
# Prints what changed; with --issue (GitHub Actions, needs gh), keeps one open issue
# listing the packages waiting for review and closes it once there are none.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
title="AUR updates to review"

lines=()
while read -r name pin _; do
    latest=$(git ls-remote "https://aur.archlinux.org/$name.git" refs/heads/master | cut -f1)
    if [[ -z $latest ]]; then
        lines+=("- **$name**: couldn't reach its AUR repo (removed or renamed?)")
    elif [[ $latest != "$pin" ]]; then
        lines+=("- **$name**: \`${pin:0:10}\` → \`${latest:0:10}\` ([changes](https://aur.archlinux.org/cgit/aur.git/diff/?h=$name&id=$latest&id2=$pin))")
    fi
done < <(grep -vE '^\s*(#|$)' "$root/packages/aur.list")

if [[ ${#lines[@]} -eq 0 ]]; then echo "All AUR packages are at their reviewed commits."; else printf '%s\n' "${lines[@]}"; fi
[[ ${1:-} == --issue ]] || exit 0

number=$(gh issue list --state open --search "in:title \"$title\"" --json number,title \
    --jq "map(select(.title == \"$title\")) | .[0].number // empty")
if [[ ${#lines[@]} -eq 0 ]]; then
    if [[ -n $number ]]; then gh issue close "$number" --comment "All AUR packages are at their reviewed commits again."; fi
    exit 0
fi
body=$(cat <<BODY
These AUR packages changed since their reviewed commits in \`packages/aur.list\`. Builds keep
using the reviewed commits until you take the new ones:

$(printf '%s\n' "${lines[@]}")

To review: \`tools/build-repo.sh --review\` shows each PKGBUILD diff and records the commits
you accept in \`packages/aur.list\`. Commit and push that file to rebuild and publish.

_Updated by the weekly AUR check._
BODY
)
if [[ -n $number ]]; then gh issue edit "$number" --body "$body"; else gh issue create --title "$title" --body "$body"; fi
