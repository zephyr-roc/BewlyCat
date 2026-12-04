#!/usr/bin/env bash
set -euo pipefail

# Immutable resolution on yab-compat-1.8.5. Its parents are the fork,
# BewlyCat main, and BewlyCat-Safari safari, in that order.
compat=b1c03a1b7df7f7bce56b300dc05e299a9888d897
git config user.name "Yab build"
git config user.email "ci@localhost"

fetch_source() {
  local repo=$1 ref=$2
  git check-ref-format "refs/build-input/$ref" || return 1
  git fetch --no-tags -- "https://github.com/$repo.git" "$ref" || return 1
  git rev-parse --verify 'FETCH_HEAD^{commit}'
}

main_sha=$(fetch_source keleus/BewlyCat "$UPSTREAM_REF")
safari_sha=$(fetch_source shiinayane/BewlyCat-Safari "$SAFARI_REF")
if ! git cat-file -e "$compat^{commit}" 2>/dev/null; then
  git fetch --no-tags origin "$compat"
fi

# Historical input pairs can predate this resolution and must not inherit it.
use_compat=false
if git merge-base --is-ancestor "$compat^1" HEAD &&
   git merge-base --is-ancestor "$compat^2" "$main_sha"; then
  if git merge-base --is-ancestor "$compat^3" "$safari_sha"; then
    use_compat=true
  elif [[ "$SAFARI_REF" == safari ]] &&
       git merge-base --is-ancestor "$(git merge-base "$compat^2" "$compat^3")" "$safari_sha"; then
    use_compat=true
  fi
fi

if [[ "$use_compat" == true ]]; then
  git merge --no-edit "$compat"
fi
git merge --no-edit "$main_sha"
if [[ "$use_compat" == true ]] && ! git merge-base --is-ancestor "$compat^3" "$safari_sha"; then
  # Safari rebases its patches onto releases. Compare with its previous tree
  # to avoid replaying the same patches. A new content conflict stops the build.
  if ! result=$(git merge-tree --write-tree --merge-base="$compat^3" HEAD "$safari_sha"); then
    echo "$result" >&2
    exit 1
  fi
  merged=$(git commit-tree "$result" -p HEAD -p "$safari_sha" -m 'Integrate rebased Safari updates')
  git merge --ff-only "$merged"
else
  git merge --no-edit "$safari_sha"
fi

source_link() {
  printf -- '- [%s @ %s](%s/%s/commit/%s)\n' "$1" "${2:0:7}" "$GITHUB_SERVER_URL" "$1" "$2"
}
{
  source_link "$GITHUB_REPOSITORY" "$GITHUB_SHA"
  source_link keleus/BewlyCat "$main_sha"
  source_link shiinayane/BewlyCat-Safari "$safari_sha"
} >> "$GITHUB_STEP_SUMMARY"
printf 'zip=BewlyCat-Yab-%s-%s-%s-%s.zip\n' "$(jq -er .version package.json)" \
  "${GITHUB_SHA:0:12}" "${main_sha:0:12}" "${safari_sha:0:12}" >> "$GITHUB_OUTPUT"
