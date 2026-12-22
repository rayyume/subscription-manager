#!/usr/bin/env bash
set -euo pipefail
old=$(cat .upstream-revision)
new=${1:?expected upstream commit required}
[[ $old =~ ^[0-9a-f]{40}$ && $new =~ ^[0-9a-f]{40}$ ]]
git fetch --no-tags https://github.com/wangwangit/SubsTracker.git master
[[ $(git rev-parse FETCH_HEAD) == "$new" ]] || { echo 'Upstream advanced; retry next run.' >&2; exit 1; }
git merge-base --is-ancestor "$old" "$new" || { echo 'Upstream history changed; manual review required.' >&2; exit 1; }
if [[ $old == "$new" ]]; then exit 0; fi
# Cloudflare deployment configuration and migration changes need explicit review.
if ! git diff --quiet "$old" "$new" -- wrangler.toml wrangler.dev.toml src/data/migrate.js; then
  echo 'Upstream changed deployment or migration configuration; manual review required.' >&2; exit 1
fi
if ! git diff --quiet "$old" "$new" -- .upstream-revision scripts/sync-upstream.sh; then
  echo 'Upstream overlaps local sync control files; manual review required.' >&2; exit 1
fi
patch=$(mktemp)
trap 'rm -f "$patch"' EXIT
git diff --binary "$old" "$new" -- . ':(exclude).github/**' ':(exclude)wrangler.toml' > "$patch"
if [[ -s $patch ]]; then git apply --check "$patch"; git apply --index "$patch"; fi
printf '%s\n' "$new" > .upstream-revision
git add .upstream-revision
