# Example: kind with Ollama

Runs the Touchline in-app agents on a local kind cluster against Ollama, with telemetry in Grafana
Cloud. No AWS account is needed: the module runs with `model_backend = "ollama"` and the AWS
provider is configured with placeholder keys.

Steps, limits and what is left out are in [docs/local-kind.md](../../docs/local-kind.md).

```bash
cp examples/kind/terraform.tfvars.example examples/kind/terraform.tfvars   # gitignored
tofu -chdir=examples/kind init
tofu -chdir=examples/kind apply
```

State is local and holds every generated credential; use a state separate from any AWS deployment.
