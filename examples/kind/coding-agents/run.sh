#!/bin/sh
# Run one coding agent against the host's Ollama and send its telemetry to the Grafana Cloud stack
# that the kind deployment already writes to. Usage: run.sh <claude|codex|pi|opencode> "<prompt>"
set -eu
agent="${1:?usage: run.sh <claude|codex|pi|opencode> \"<prompt>\"}"; shift
prompt="${*:-Read README.md and summarize it in one sentence}"
context="${KUBE_CONTEXT:-$(kubectl config current-context)}"
namespace="${NAMESPACE:-touchline}"
image="${IMAGE:-local/gc-agento11y-coding-agents:dev}"
here="$(cd "$(dirname "$0")" && pwd)"

secret() { # secret <name> <key>: the cluster API times out now and then, so retry
  for _ in 1 2 3 4 5; do
    v=$(kubectl --context "$context" -n "$namespace" get secret "$1" -o "jsonpath={.data.$2}" 2>/dev/null | base64 -d) || v=""
    [ -n "$v" ] && { printf %s "$v"; return; }
    sleep 3
  done
  echo "could not read $1/$2 from $context/$namespace" >&2; exit 1
}

docker image inspect "$image" >/dev/null 2>&1 || docker build -t "$image" "$here"

OTLP_ENDPOINT=$(secret touchline-grafana-otlp endpoint)
OTLP_AUTH=$(printf '%s:%s' "$(secret touchline-grafana-otlp username)" "$(secret touchline-grafana-otlp password)" | base64 | tr -d '\n')
AGENTO11Y_ENDPOINT=$(secret touchline-agento11y endpoint)
AGENTO11Y_TENANT=$(secret touchline-agento11y tenant_id)
AGENTO11Y_TOKEN=$(secret touchline-agento11y token)
export OTLP_ENDPOINT OTLP_AUTH AGENTO11Y_ENDPOINT AGENTO11Y_TENANT AGENTO11Y_TOKEN
export NAMESPACE="$namespace" DEV_EMAIL="${DEV_EMAIL:-dev@example.com}" DEV_TEAM="${DEV_TEAM:-platform}"
export PRICE_INPUT="${PRICE_INPUT:-1.10}" PRICE_OUTPUT="${PRICE_OUTPUT:-5.50}"
export OLLAMA_URL="${OLLAMA_URL:-http://host.docker.internal:11434}" OLLAMA_MODEL="${OLLAMA_MODEL:-qwen3:8b}"

# `-e NAME` passes the value from this environment, so no secret appears in the process list.
exec docker run --rm \
  -e OTLP_ENDPOINT -e OTLP_AUTH -e AGENTO11Y_ENDPOINT -e AGENTO11Y_TENANT -e AGENTO11Y_TOKEN \
  -e NAMESPACE -e DEV_EMAIL -e DEV_TEAM -e OLLAMA_URL -e OLLAMA_MODEL -e PRICE_INPUT -e PRICE_OUTPUT \
  -v "$here/entrypoint.sh:/entrypoint.sh:ro" \
  "$image" /entrypoint.sh "$agent" "$prompt"
