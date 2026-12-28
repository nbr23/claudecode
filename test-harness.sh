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
  --network none --volume /home/node/.cache \
  --entrypoint harness-doctor "$image" \
  claude "$CLAUDE_VERSION" \
  codex "$CODEX_VERSION" \
  opencode "$OPENCODE_VERSION" \
  agy "$antigravity_version"
