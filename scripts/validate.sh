#!/usr/bin/env bash
# Check formatting, then validate every root module. Needs no AWS access.
set -euo pipefail
cd "$(dirname "$0")/.."

export TF_IN_AUTOMATION=1
export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$(mktemp -d)}"

terraform fmt -check -recursive -diff

for dir in bootstrap stacks/*/; do
  [ -d "$dir" ] || continue
  dir="${dir%/}"
  echo "== $dir"
  terraform -chdir="$dir" init -backend=false -input=false -lockfile=readonly >/dev/null
  terraform -chdir="$dir" validate
done

for dir in modules/*/; do
  [ -d "$dir/tests" ] || continue
  echo "== $dir (tests)"
  terraform -chdir="$dir" init -backend=false -input=false >/dev/null
  terraform -chdir="$dir" test
done

echo "== CloudFront functions"
node --test modules/*/functions/*.test.mjs
