#!/bin/sh
# One request per harness and model, so the dashboards show a few models side by side.
# Usage: run-all.sh ["<prompt>"]   MODELS="qwen3:8b qwen3:4b-instruct" AGENTS="claude codex pi"
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
prompt="${1:-Read README.md and summarize it in one sentence}"
for model in ${MODELS:-qwen3:8b qwen3:4b-instruct}; do
  for agent in ${AGENTS:-claude codex pi}; do
    echo "== $agent on $model"
    OLLAMA_MODEL="$model" "$here/run.sh" "$agent" "$prompt" || echo "$agent on $model failed (continuing)" >&2
  done
done
