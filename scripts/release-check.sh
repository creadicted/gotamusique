#!/usr/bin/env bash
# Decides whether a push to master publishes a release (used by .github/workflows/auto-release.yml).
#
# A release is published when VERSION changed in the push and its tag (vX.Y.Z) does not exist yet.
# Inputs (environment): EVENT_NAME (push or workflow_dispatch), BEFORE (the commit master pointed at
# before the push), SHA (the pushed commit, default HEAD). Writes `version`, `tag` and `publish` to
# $GITHUB_OUTPUT (or stdout when that is not set). Exits non-zero when a release is due but cannot be made.
set -euo pipefail

EVENT_NAME="${EVENT_NAME:-push}"
BEFORE="${BEFORE:-}"
SHA="${SHA:-HEAD}"
out="${GITHUB_OUTPUT:-/dev/stdout}"

version="$(tr -d '[:space:]' < VERSION)"
version="${version#v}" # VERSION may be written with or without the leading v
tag="v$version"

if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
  echo "::error::VERSION '$version' is not a semantic version (X.Y.Z or X.Y.Z-pre.N)"
  exit 1
fi

# Did this push change VERSION? A run started by hand counts as changed, so a missed release can be made up.
changed=true
if [ "$EVENT_NAME" = push ] && [ -n "$BEFORE" ] && ! [[ "$BEFORE" =~ ^0+$ ]] && git cat-file -e "$BEFORE^{commit}" 2>/dev/null; then
  if git diff --quiet "$BEFORE" "$SHA" -- VERSION; then changed=false; fi
fi

publish=false
if [ "$changed" = true ]; then
  if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    echo "Tag $tag already exists: nothing to publish."
  else
    if ! grep -qF "## [$version]" CHANGELOG.md; then
      echo "::error::VERSION is $version but CHANGELOG.md has no '## [$version]' entry"
      exit 1
    fi
    publish=true
  fi
else
  echo "VERSION did not change in this push: no release."
fi

{ echo "version=$version"; echo "tag=$tag"; echo "publish=$publish"; } >> "$out"
echo "version $version, tag $tag, publish $publish"
