#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

CLAUDE_VERSION=$(jq -er '.devDependencies["@anthropic-ai/claude-code"]' package.json)
CODEX_VERSION=$(jq -er '.dependencies["@openai/codex"]' package.json)
OPENCODE_VERSION=$(jq -er '.devDependencies["@opencode/cli"]' package.json)
OPENCODE_GEMINI_AUTH_VERSION=$(jq -er '.devDependencies["opencode-gemini-auth"]' package.json)
antigravity_version=$(sed -n 's/^ARG ANTIGRAVITY_VERSION=//p' Dockerfile.antigravity)
export CLAUDE_VERSION CODEX_VERSION OPENCODE_VERSION OPENCODE_GEMINI_AUTH_VERSION

if (($#)); then
  image=$1
else
  image=nbr23/claudecode:test
  platform=$(docker version --format '{{.Server.Os}}/{{.Server.Arch}}')
  CACHE_SUFFIX="-${platform#*/}" docker buildx bake harness --load \
    --set "harness.platform=$platform" \
    --set "harness.tags=$image" \
    --set harness.cache-to=
fi

docker run --rm --init --cap-drop ALL --security-opt no-new-privileges \
  --entrypoint bash "$image" -euo pipefail -c '
  if [[ $(id -u) != 1000 ]]; then
    echo "expected uid 1000, got $(id -u)" >&2
    exit 1
  fi
  failed=0
  while (($#)); do
    output=$("$1" --version) || output="exit status $?"
    actual=$(grep -oEm1 "[0-9]+\.[0-9]+\.[0-9]+" <<<"$output" | head -n 1) || actual=$output
    if [[ $actual == "$2" ]]; then
      echo "$1 $actual"
    else
      echo "$1: expected $2, got $actual" >&2
      failed=1
    fi
    shift 2
  done
  exit "$failed"
' test-harness \
  claude "$CLAUDE_VERSION" \
  codex "$CODEX_VERSION" \
  opencode "$OPENCODE_VERSION" \
  agy "$antigravity_version"
