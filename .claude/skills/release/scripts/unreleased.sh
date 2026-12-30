#!/usr/bin/env bash
# Show what has changed since the last release.
#
# Usage: unreleased.sh [ref]             a summary for a person
#        unreleased.sh --actions [ref]   only "name old new" lines
#
# `ref` defaults to origin/main. The last release is the highest vX.Y.Z tag
# on origin.
#
# The summary lists the changelog fragments, the reusable workflows that
# differ from the release, and each action in them whose version changed.
# Dependabot pull requests add no changelog fragment, so that list is how an
# action update gets into the release notes: an action that a reusable
# workflow runs is code that runs in every technote that calls it.
set -euo pipefail

mode=summary
if [ "${1:-}" = "--actions" ]; then
  mode=actions
  shift
fi
ref="${1:-origin/main}"

cd "$(git rev-parse --show-toplevel)"
# Origin's tags are read into a namespace of their own. The clone's own tags
# are not used: a local tag can be stale or hand-made, and `git fetch --tags`
# fails once the floating major tag has moved on origin.
git fetch --quiet origin
git fetch --quiet --prune origin '+refs/tags/v*:refs/origin-tags/v*'
commit="$(git rev-parse --verify --quiet "${ref}^{commit}")" || {
  echo "::FAIL:: '$ref' is not a commit." >&2
  exit 1
}
last="$(git for-each-ref --format='%(refname:strip=2)' refs/origin-tags/ |
  grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sed 's/^v//' |
  sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
if [ -z "$last" ]; then
  echo "::FAIL:: origin has no vX.Y.Z tag to compare with." >&2
  exit 1
fi
last_ref="refs/origin-tags/v$last"
last="v$last"

# The reusable workflows at a commit: the files that technotes call.
reusable() {
  git ls-tree -r --name-only "$1" .github/workflows/ | while read -r file; do
    if git show "$1:$file" | grep -Eq '^[[:space:]]*workflow_call:'; then
      printf '%s\n' "$file"
    fi
  done
}

# "name version sha" for each action that the reusable workflows run at a
# commit. The version is the one in the trailing comment of a pin
# (`uses: owner/repo@<sha> # v1.2.3`), or the ref itself for an action
# referenced by tag (`uses: owner/repo@v4`). `sha` is `-` unless the action
# is pinned by commit.
pins() {
  reusable "$1" | while read -r file; do
    git show "$1:$file"
  done | awk '
    /^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]/ {
      line = $0
      sub(/^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*/, "", line)
      comment = ""
      at = match(line, /[[:space:]]+#/)
      if (at) {
        comment = substr(line, at)
        line = substr(line, 1, at - 1)
        sub(/^[[:space:]]+#[[:space:]]*/, "", comment)
        sub(/[[:space:]].*$/, "", comment)
      }
      gsub(/["\047]/, "", line)
      gsub(/[[:space:]]+$/, "", line)
      if (line ~ /^\.\// || line ~ /^docker:/) next
      at = index(line, "@")
      if (!at) next
      name = substr(line, 1, at - 1)
      target = substr(line, at + 1)
      sha = (length(target) == 40 && target ~ /^[0-9a-f]+$/) ? target : "-"
      version = (comment != "") ? comment : target
      sub(/^v/, "", version)
      if (version == sha) version = substr(sha, 1, 12)
      print name, version, sha
    }' | sort -u
}

# Join the two lists by action name. An action can be used at more than one
# version, so versions are compared as sets. An action whose version is the
# same but whose pinned commit changed is reported with the new commit.
changes="$(
  {
    pins "$last_ref" | sed 's/^/old /'
    pins "$commit" | sed 's/^/new /'
  } | awk '
    function add(list, item) { return list (list ? "," : "") item }
    $1 == "old" { oldv[$2] = add(oldv[$2], $3); if ($4 != "-") olds[$2] = add(olds[$2], $4) }
    $1 == "new" { newv[$2] = add(newv[$2], $3); if ($4 != "-") news[$2] = add(news[$2], $4) }
    END {
      for (name in oldv) names[name] = 1
      for (name in newv) names[name] = 1
      for (name in names) {
        before = (name in oldv) ? oldv[name] : "-"
        after = (name in newv) ? newv[name] : "-"
        if (before != after) {
          print name, before, after
        } else if (olds[name] != "" && news[name] != "" && olds[name] != news[name]) {
          print name, before, after "@" substr(news[name], 1, 12)
        }
      }
    }' | sort
)"

if [ "$mode" = actions ]; then
  [ -z "$changes" ] || printf '%s\n' "$changes"
  exit 0
fi

fragments="$(git ls-tree --name-only "$commit" changelog.d/ |
  grep -Ev '^changelog\.d/(_.*|scriv\.ini)$' || true)"
files="$({ reusable "$last_ref"; reusable "$commit"; } | sort -u)"
shipped=''
if [ -n "$files" ]; then
  # shellcheck disable=SC2086
  shipped="$(git diff --name-only "$last_ref" "$commit" -- $files)"
fi

echo "=== $ref ($commit) since $last ==="
echo "Changelog fragments:"
if [ -n "$fragments" ]; then printf '%s\n' "$fragments" | sed 's/^/  /'; else echo "  none"; fi
echo "Reusable workflows that differ from $last:"
if [ -n "$shipped" ]; then printf '%s\n' "$shipped" | sed 's/^/  /'; else echo "  none"; fi
echo "Actions that changed (- means not used):"
if [ -n "$changes" ]; then
  printf '%s\n' "$changes" | awk '{printf "  %s: %s -> %s\n", $1, $2, $3}'
else
  echo "  none"
fi
if [ -z "$fragments" ] && [ -z "$shipped" ]; then
  echo "Nothing to release: no fragments, and the reusable workflows are the ones in $last."
fi
