#!/bin/sh
# Runs one coding agent against Ollama inside the container. Secrets arrive as environment
# variables from run.sh; nothing is printed.
set -eu
agent="$1"; shift
prompt="$*"
: "${OLLAMA_URL:?}" "${OLLAMA_MODEL:?}"
mkdir -p "$HOME/.config/agento11y" "$HOME/.pi/agent"
# Count the tokens each session uses so it can be priced; the agents talk to this proxy.
export USAGE_FILE=/tmp/usage.json REAL_URL="$OLLAMA_URL"
node /opt/usage-proxy.mjs &
OLLAMA_URL=http://127.0.0.1:11435
[ -d /work/.git ] || git init -q /work
[ -f /work/README.md ] || printf '# Touchline demo\n\nA football-news site whose answers come from a small team of AI agents.\n' > /work/README.md
printf '%s' "$AGENTO11Y_TOKEN" | agento11y login --endpoint "$AGENTO11Y_ENDPOINT" --tenant "$AGENTO11Y_TENANT" \
  --token-stdin --otlp-endpoint "$OTLP_ENDPOINT" >/dev/null
# The dashboards select on these exact names and tags, the same ones the EC2 host renders.
case "$agent" in
  claude) export AGENTO11Y_AGENT_NAME="claude-code/${NAMESPACE}"; label=claude-code ;;
  *) export AGENTO11Y_AGENT_NAME="${agent}-${NAMESPACE}"; label="$agent" ;;
esac
export AGENTO11Y_TAGS="service.namespace=${NAMESPACE},team=${DEV_TEAM}" AGENTO11Y_USER_ID="$DEV_EMAIL" \
  AGENTO11Y_AUTO_CODING_AGENT_TAGS=false
tags=""
started=$(date -u +%FT%TZ)
rc=0
case "$agent" in
  claude)
    export ANTHROPIC_BASE_URL="$OLLAMA_URL" ANTHROPIC_API_KEY=ollama ANTHROPIC_MODEL="$OLLAMA_MODEL"
    export CLAUDE_CODE_ENABLE_TELEMETRY=1 OTEL_METRICS_EXPORTER=otlp OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf
    export OTEL_EXPORTER_OTLP_ENDPOINT="$OTLP_ENDPOINT" OTEL_EXPORTER_OTLP_HEADERS="Authorization=Basic $OTLP_AUTH"
    # Mimir takes cumulative series only, and a short interval keeps a one-shot session from
    # exiting before its first export.
    export OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE=cumulative OTEL_METRIC_EXPORT_INTERVAL=2000
    export OTEL_RESOURCE_ATTRIBUTES="service.namespace=${NAMESPACE},service.name=claude-code,user.email=${DEV_EMAIL},user.groups=${DEV_TEAM}"
    # shellcheck disable=SC2086
    agento11y claude $tags -- -p "$prompt" --max-turns 8 || rc=$?
    sleep 8
    ;;
  codex)
    export CODEX_OSS_BASE_URL="$OLLAMA_URL/v1" OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE=cumulative
    export OTEL_RESOURCE_ATTRIBUTES="service.namespace=${NAMESPACE},team=${DEV_TEAM},service.instance.id=local-coding-agents"
    # Native OTLP: Codex 0.177 drops even custom metrics when analytics is off.
    mkdir -p "$HOME/.codex"
    {
      printf '[analytics]\nenabled = true\n[feedback]\nenabled = false\n'
      printf '[otel]\nenvironment = "demo"\nlog_user_prompt = false\nlog_agent_responses = false\n'
      for kv in exporter:logs trace_exporter:traces metrics_exporter:metrics; do
        printf '[otel.%s.otlp-http]\nendpoint = "%s/v1/%s"\nprotocol = "binary"\n' "${kv%%:*}" "$OTLP_ENDPOINT" "${kv##*:}"
        printf '[otel.%s.otlp-http.headers]\nAuthorization = "Basic %s"\n' "${kv%%:*}" "$OTLP_AUTH"
      done
      printf '[otel.span_attributes]\n"service.namespace" = "%s"\n"team" = "%s"\n' "$NAMESPACE" "$DEV_TEAM"
    } > "$HOME/.codex/config.toml"
    # bubblewrap cannot create a namespace in an unprivileged container, so the container itself
    # is the sandbox here.
    # shellcheck disable=SC2086
    agento11y codex $tags -- exec --skip-git-repo-check --oss --local-provider ollama -m "$OLLAMA_MODEL" \
      --dangerously-bypass-approvals-and-sandbox "$prompt" || rc=$?
    ;;
  pi)
    jq -n --arg url "$OLLAMA_URL/v1" --arg model "$OLLAMA_MODEL" \
      '{providers: {ollama: {baseUrl: $url, api: "openai-completions", apiKey: "ollama", models: [{id: $model}]}}}' \
      > "$HOME/.pi/agent/models.json"
    # shellcheck disable=SC2086
    agento11y pi $tags -- --provider ollama --model "$OLLAMA_MODEL" -p "$prompt" || rc=$?
    ;;
  opencode)
    export OPENCODE_CONFIG_CONTENT
    OPENCODE_CONFIG_CONTENT=$(jq -nc --arg url "$OLLAMA_URL/v1" --arg model "$OLLAMA_MODEL" \
      '{provider: {ollama: {npm: "@ai-sdk/openai-compatible", options: {baseURL: $url}, models: {($model): {}}}}}')
    # shellcheck disable=SC2086
    agento11y opencode $tags -- run -m "ollama/$OLLAMA_MODEL" "$prompt" || rc=$?
    ;;
  *) echo "unknown agent: $agent (claude, codex, pi, opencode)" >&2; exit 2 ;;
esac

# The coding-agent dashboards also read one dev_session log line per session, which the EC2
# workstation writes. Send the same event to the stack's OTLP logs endpoint.
# Notional price, USD per million tokens: the same Haiku-equivalent default as the cost panels.
usage=$(cat "$USAGE_FILE" 2>/dev/null || echo '{"input":0,"output":0,"requests":0}')
cost=$(printf '%s' "$usage" | jq -c --argjson pi "${PRICE_INPUT:-1.10}" --argjson po "${PRICE_OUTPUT:-5.50}" '(.input * $pi + .output * $po) / 1000000')
requests=$(printf '%s' "$usage" | jq -c '.requests')
body=$(jq -cn --arg agent "$label" --arg started "$started" --arg developer "$DEV_EMAIL" --arg team "$DEV_TEAM" \
  --arg model "$OLLAMA_MODEL" --arg prompt "$prompt" --argjson rc "$rc" \
  --argjson cost "$cost" --argjson turns "$requests" '
  {event: "dev_session", agent: $agent, started: $started, developer: $developer, team: $team,
   scenario: "local-ollama", title: ($prompt | .[0:72]), model: $model, effort: "none", budget_usd: 0,
   rc: $rc, pii_probe: false, guard_blocked: false, subtype: (if $rc == 0 then "success" else "error" end),
   is_error: ($rc != 0), cost_usd: $cost, turns: $turns, user_turns: 1, abandoned: false, denials: [],
   session_id: null, error: null}')
jq -cn --arg body "$body" --arg ns "$NAMESPACE" --arg ts "$(date +%s)000000000" '
  {resourceLogs: [{resource: {attributes: [
      {key: "service.name", value: {stringValue: ($ns + "-agent-host")}},
      {key: "service.namespace", value: {stringValue: $ns}}]},
    scopeLogs: [{logRecords: [{timeUnixNano: $ts, severityText: "INFO", body: {stringValue: $body}}]}]}]}' \
  | curl -fsS -o /dev/null -X POST -H "Authorization: Basic $OTLP_AUTH" -H 'Content-Type: application/json' \
      --data-binary @- "$OTLP_ENDPOINT/v1/logs" || echo "dev_session log not delivered" >&2
exit "$rc"
