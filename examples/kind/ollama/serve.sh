#!/bin/sh
# Restart the host's Ollama with the settings Terraform passes in, then pull the models. It only
# stops a server it started (pid file) or the Homebrew service; any other server on the port is
# left alone and the script fails with a message. Settings arrive as OLLAMA_* environment variables.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
pidfile="$here/ollama.pid"
log="$here/ollama.log"
base="http://127.0.0.1:${OLLAMA_PORT:-11434}"

command -v ollama >/dev/null || { echo "ollama is not installed" >&2; exit 1; }
up() { curl -fsS -o /dev/null "$base/api/version" 2>/dev/null; }

if [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; then
  kill "$(cat "$pidfile")"
elif command -v brew >/dev/null && brew services list 2>/dev/null | grep -E '^ollama +started' >/dev/null; then
  brew services stop ollama >/dev/null
elif up; then
  echo "An Ollama server that this module did not start is already on $base. Stop it and apply again." >&2
  exit 1
fi
rm -f "$pidfile"
for _ in $(seq 1 20); do up || break; sleep 1; done
up && { echo "Ollama is still answering on $base after the stop" >&2; exit 1; }

nohup ollama serve > "$log" 2>&1 &
echo $! > "$pidfile"
for _ in $(seq 1 30); do up && break; sleep 1; done
up || { echo "Ollama did not come up; see $log" >&2; exit 1; }

for model in $MODELS; do ollama pull "$model"; done
