# Coding agents on local Ollama

Runs Claude Code, Codex, pi or OpenCode against the Ollama on your host, so the coding-agent
dashboards fill from the same kind deployment as the in-app agents. A throwaway container per
run, built from `Dockerfile` here.

```sh
KUBE_CONTEXT=kind-touchline ./run.sh claude "Read README.md and summarize it in one sentence"
./run.sh pi "..."
./run.sh codex "..."
./run.sh opencode "..."
```

`run.sh` reads the OTLP and Agent Observability credentials from the deployment's Secrets in the
`touchline` namespace and passes them to the container as environment variables. It never prints
them. `DEV_EMAIL` and `DEV_TEAM` become the `user.email` and `user.groups` the Claude Code
dashboard groups by. `OLLAMA_MODEL` defaults to `qwen3:8b`.

Ollama must listen on all interfaces and keep a long context, or Claude Code ignores its prompt:

```sh
OLLAMA_HOST=0.0.0.0 OLLAMA_CONTEXT_LENGTH=32768 ollama serve
```

To show a few models side by side, run one request per harness and model:

```sh
MODELS="qwen3:8b qwen3:4b-instruct" ./run-all.sh
```

What to expect:

- Each session carries the agent name and tags the dashboards select on (`claude-code/<namespace>`,
  `codex-<namespace>`, `pi-<namespace>`, tag `service.namespace`, `team`) and sends one
  `dev_session` log line, as the EC2 workstation does.
- Claude Code and Codex send their own OTLP metrics straight to the stack, with cumulative
  temporality because Mimir rejects delta series. Claude Code prices only models it knows, so its
  cost stays 0 for a local model. Tokens, sessions and active time fill in.
- Codex runs with its sandbox off because bubblewrap cannot start in an unprivileged container; the
  container is the sandbox. Its hooks come from a managed config, the same file as the workstation
  image, so `codex exec` exports turns without the interactive trust step.
- Each run is a new process, so `codex_hooks_run_total` restarts at the same value every time and
  the Codex hook panel reads 0 here. Token, session and tool panels are not affected.
- Session cost in the `dev_session` line is a notional estimate: a small proxy in front of Ollama
  totals each session's tokens, priced at `PRICE_INPUT` and `PRICE_OUTPUT` USD per million (default
  1.10 and 5.50, the same Haiku-equivalent rate as the Touchline cost panels). It is not a bill.
- pi's budget and IAM wiring is AWS only and is not part of this runner.
