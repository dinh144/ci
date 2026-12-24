#!/usr/bin/env bash
# Adds the CI kit to a repository. Existing files are never overwritten.
set -euo pipefail

usage() {
  echo "usage: bootstrap.sh [--dry-run] [--ref TAG] TARGET_REPO STACK... (stacks: py pnpm go android)"
  echo "       bootstrap.sh --self-test"
}
die() { echo "error: $*" >&2; exit 1; }

kit=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ref=v0.2.0
dry=0

self_test() {
  local tmp f before
  tmp=$(mktemp -d)
  # shellcheck disable=SC2064 # expand now: tmp is local
  trap "rm -rf '$tmp'" EXIT
  mkdir "$tmp/all" "$tmp/dry" "$tmp/own"

  bash "$kit/bootstrap.sh" --dry-run "$tmp/dry" go >/dev/null
  [ -z "$(ls -A "$tmp/dry")" ] || die "dry run wrote files"

  bash "$kit/bootstrap.sh" "$tmp/all" py pnpm go android >/dev/null
  for f in .github/workflows/ci.yml .github/dependabot.yml .github/zizmor.yml AGENTS.md; do
    [ -s "$tmp/all/$f" ] || die "missing $f"
  done
  for f in baseline py-uv pnpm go android; do
    grep -q "dinh144/ci/.github/workflows/$f.yml@$ref" "$tmp/all/.github/workflows/ci.yml" || die "caller lacks $f"
  done
  [ "$(grep -c package-ecosystem "$tmp/all/.github/dependabot.yml")" = 5 ] || die "expected 5 ecosystems"

  ! grep -q playwright.yml "$tmp/all/.github/workflows/ci.yml" || die "e2e job without a Playwright config"
  mkdir "$tmp/e2e"
  touch "$tmp/e2e/playwright.config.ts"
  bash "$kit/bootstrap.sh" "$tmp/e2e" pnpm >/dev/null
  grep -q "dinh144/ci/.github/workflows/playwright.yml@$ref" "$tmp/e2e/.github/workflows/ci.yml" || die "caller lacks playwright"
  grep -q "needs: web" "$tmp/e2e/.github/workflows/ci.yml" || die "e2e job does not wait for the build"

  before=$(cd "$tmp/all" && find . -type f -exec cksum {} + | sort)
  bash "$kit/bootstrap.sh" "$tmp/all" py pnpm go android >/dev/null
  [ "$before" = "$(cd "$tmp/all" && find . -type f -exec cksum {} + | sort)" ] || die "second run changed files"

  echo "# Mine" >"$tmp/own/AGENTS.md"
  bash "$kit/bootstrap.sh" "$tmp/own" go >/dev/null
  [ "$(head -n 1 "$tmp/own/AGENTS.md")" = "# Mine" ] || die "AGENTS.md was overwritten"
  grep -q "## Tests and CI" "$tmp/own/AGENTS.md" || die "AGENTS.md section not appended"
  [ "$(grep -c package-ecosystem "$tmp/own/.github/dependabot.yml")" = 2 ] || die "expected 2 ecosystems"
  echo "self-test passed"
}

# Writes stdin to TARGET/$1 unless that file already exists.
put() {
  local dest=$target/$1 content
  content=$(cat)
  if [ -e "$dest" ]; then
    if [ "$content" = "$(cat "$dest")" ]; then echo "unchanged $1"; else echo "kept $1 (exists and differs; merge by hand)"; fi
  elif [ "$dry" = 1 ]; then
    echo "would write $1"
  else
    mkdir -p "$(dirname "$dest")"
    printf '%s\n' "$content" >"$dest"
    echo "wrote $1"
  fi
}

caller() {
  local s
  cat <<YAML
name: CI

on:
  pull_request:
  push:
    branches: [main]
  workflow_dispatch:

concurrency:
  group: ci-\${{ github.event.pull_request.number || github.ref }}
  cancel-in-progress: true

permissions: {}

jobs:
YAML
  job baseline baseline
  if [[ " $stacks " == *" py "* ]]; then job python py-uv; fi
  if [[ " $stacks " == *" pnpm "* ]]; then
    job web pnpm
    if compgen -G "$target/playwright.config.*" >/dev/null; then
      job e2e playwright
      echo "    needs: web"
    fi
  fi
  for s in go android; do
    if [[ " $stacks " == *" $s "* ]]; then job "$s" "$s"; fi
  done
}

# job NAME WORKFLOW
job() {
  printf '  %s:\n    permissions:\n      contents: read\n    uses: dinh144/ci/.github/workflows/%s.yml@%s\n' "$1" "$2" "$ref"
}

# Keeps the github-actions block plus one block per requested stack.
dependabot() {
  local eco=" github-actions " s
  for s in $stacks; do
    case $s in
      py) eco+="uv " ;;
      pnpm) eco+="npm " ;;
      go) eco+="gomod " ;;
      android) eco+="gradle " ;;
    esac
  done
  awk -v eco="$eco" '/package-ecosystem:/ { keep = index(eco, " " $3 " "); seen = 1 } !seen || keep' \
    "$kit/templates/dependabot.yml"
}

while [ $# -gt 0 ]; do
  case $1 in
    --self-test) self_test; exit 0 ;;
    --dry-run) dry=1 ;;
    --ref) [ $# -ge 2 ] || die "--ref needs a value"; ref=$2; shift ;;
    -h | --help) usage; exit 0 ;;
    -*) die "unknown option $1" ;;
    *) break ;;
  esac
  shift
done

[ $# -ge 2 ] || { usage >&2; exit 1; }
[[ $ref =~ ^[A-Za-z0-9._/-]+$ ]] || die "invalid ref"
target=$1
shift
[ -d "$target" ] || die "not a directory: $target"
for s in "$@"; do
  case $s in py | pnpm | go | android) ;; *) die "unknown stack: $s" ;; esac
done
stacks="$*"

caller | put .github/workflows/ci.yml
dependabot | put .github/dependabot.yml
put .github/zizmor.yml <"$kit/templates/zizmor.yml"

if [ -e "$target/AGENTS.md" ] && ! grep -q '^## Tests and CI$' "$target/AGENTS.md"; then
  if [ "$dry" = 1 ]; then
    echo "would append to AGENTS.md"
  else
    { echo; cat "$kit/templates/AGENTS.md"; } >>"$target/AGENTS.md"
    echo "appended to AGENTS.md"
  fi
else
  put AGENTS.md <"$kit/templates/AGENTS.md"
fi
