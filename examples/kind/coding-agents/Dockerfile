# Coding agents for the local kind deployment: Claude Code, Codex, pi and OpenCode, all pointed at
# the host's Ollama, with the Agent Observability CLI capturing sessions. A throwaway demo image,
# not the EC2 dev-workstation image.
FROM golang:1.27.5-bookworm AS agento11y
ARG AGENTO11Y_VERSION=v0.58.0
RUN GOBIN=/out go install github.com/grafana/agento11y/plugins/agento11y/cmd/agento11y@${AGENTO11Y_VERSION}

FROM node:26-bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl ca-certificates git jq \
    && rm -rf /var/lib/apt/lists/*
COPY --from=agento11y /out/agento11y /usr/local/bin/agento11y
RUN npm install -g --no-fund --no-audit \
      @anthropic-ai/claude-code @openai/codex @earendil-works/pi-coding-agent opencode-ai \
    && npm cache clean --force
# Managed hooks are trusted by their root-owned location, so a one-shot `codex exec` exports turns
# without the interactive /hooks trust step. Same file as the EC2 workstation image.
COPY usage-proxy.mjs /opt/usage-proxy.mjs
COPY codex-managed-config.toml /etc/codex/config.toml
USER node
ENV HOME=/home/node
WORKDIR /work
