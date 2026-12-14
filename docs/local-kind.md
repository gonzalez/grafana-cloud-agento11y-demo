---
title: Local kind with Ollama
description: Run the in-app agents on a local kind cluster against Ollama, with telemetry in Grafana Cloud and no AWS account.
---

# Local kind with Ollama

The same module and chart run on a local kind cluster. `model_backend = "ollama"` swaps Amazon
Bedrock for a local Ollama server and turns off everything that is AWS only. The AWS deployment is
unchanged: `model_backend` defaults to `bedrock`.

## What you get and what you do not

| | AWS (`bedrock`) | kind (`ollama`) |
|---|---|---|
| In-app agents (Touchline) | Bedrock inference profiles, EKS Pod Identity | Ollama, no AWS credentials |
| Agent telemetry, traces, dashboards in Grafana Cloud | yes | yes |
| Claude Code gateway, Cognito, agent host | yes | no |
| Bedrock metric stream and invocation logging | optional | no |
| Regulatory use case | optional | no |
| Cost | Bedrock rates | notional reference price (`ollama_pricing`) |

Local inference has no list price, so the in-app cost panels and the load generator's daily budget
use a notional reference price per Ollama tag: the Haiku-equivalent 1.10 input and 5.50 output USD
per million tokens unless `ollama_pricing` sets another. It makes the dashboards behave like the AWS
deployment; it is not a bill. The Claude Code cost series is computed by Claude Code itself and
stays 0 for a model it does not price.

The Bedrock dashboard stays empty. The Agent Observability LLM-judge evaluators and the rules that
depend on them are not created, because the judges need a Bedrock judge provider on the stack. The
regex and heuristic evaluators and the guard rules still apply.

## Steps

1. Pull a model that supports tool calling and let the cluster reach it:

   ```bash
   ollama pull qwen3:8b
   OLLAMA_HOST=0.0.0.0 ollama serve
   ```

   Or let Terraform do it: `manage_ollama = true` in `examples/kind/terraform.tfvars` starts the
   host's Ollama with laptop-tuned settings (`ollama_server`: flash attention, a q8_0 KV cache,
   no idle unload, two loaded models, a 32k context) and pulls the models. It restarts a server
   it started or the Homebrew service, and refuses to touch any other server on the port.
   Changing the settings restarts Ollama and interrupts requests in flight. Set
   `ollama_server = { context_length = null }` when you do not run the coding agents.

2. Create the cluster: `kind create cluster --name touchline`.
3. Build the agents image and load it into the cluster. The published images do not include the
   Ollama backend yet, so `examples/kind` defaults to a local build (`images` variable):

   ```bash
   docker build -t local/gc-agento11y-agents:dev -f apps/agents/Dockerfile apps
   for app in site site-browser; do
     docker pull ghcr.io/rknightion/gc-agento11y-$app:<release>
     docker tag ghcr.io/rknightion/gc-agento11y-$app:<release> local/gc-agento11y-$app:dev
   done
   for app in agents site site-browser; do
     docker save --platform linux/arm64 local/gc-agento11y-$app:dev |
       docker exec -i <cluster>-control-plane ctr --namespace=k8s.io images import --digests --snapshotter=overlayfs -
   done
   ```

   Use `linux/amd64` on an Intel host. `kind load docker-image` fails on Docker Desktop's
   multi-platform image store, which is why the import goes through `ctr`. After rebuilding the
   agents image, restart the agent Deployments.
4. Configure and apply:

   ```bash
   cp examples/kind/terraform.tfvars.example examples/kind/terraform.tfvars
   $EDITOR examples/kind/terraform.tfvars      # gitignored; never commit it
   tofu -chdir=examples/kind init
   tofu -chdir=examples/kind apply
   ```

5. Reach the site: `kubectl -n touchline port-forward svc/touchline-site 8080:80`.

The AWS provider in `examples/kind` uses placeholder keys and makes no AWS calls. On Linux, replace
`ollama_base_url` with the kind network gateway address, because `host.docker.internal` is a Docker
Desktop name.

## Limits

- A local model is slow and small models call tools badly. Keep `traffic_enabled` modest.
- Reasoning models such as `qwen3` would spend the small token budget on hidden thinking, so the
  Ollama path sends `reasoning_effort: none`. Use a model that supports tool calling.
- `model_backend = "ollama"` requires `agent_host_enabled = false`, `use_cases = ["touchline"]` and
  `bedrock_invocation_logging_enabled = false`. The plan fails with a message otherwise.
- Switching an existing AWS deployment to `ollama` destroys its Bedrock profiles, IAM, Cognito and
  agent host. Use a separate state for the local one.

## Coding agents on the local model

`examples/kind/coding-agents` runs Claude Code, Codex, pi and OpenCode against the same Ollama and
sends their telemetry to the stack, so the coding-agent dashboards show local sessions. See its
README for the setup and for what stays empty (Claude Code cost, the gateway and Bedrock tabs).

Set `run_coding_agents = true` in `terraform.tfvars` and `tofu apply` starts one request per agent and
model (`coding_agent_models`) in the background once the deployment is up. The apply does not wait for
it, and a failure never fails the apply; follow `examples/kind/coding-agents/run-all.log`. It re-runs
only when the deployment is replaced or the model list changes.
