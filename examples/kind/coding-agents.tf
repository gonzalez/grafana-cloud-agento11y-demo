# Optional: run one request per coding agent (Claude Code, Codex, pi) and model after the apply, so
# the coding-agent dashboards fill without a second command. It starts coding-agents/run-all.sh in
# the background and returns at once; progress goes to coding-agents/run-all.log. It needs Docker and
# the Ollama models on this machine, and a failure never fails the apply.
variable "run_coding_agents" {
  description = "Start coding-agents/run-all.sh in the background after the apply."
  type        = bool
  default     = false
}

variable "coding_agent_models" {
  description = "Ollama model tags to run each coding agent against, one request per agent and model. Pull each first with `ollama pull`."
  type        = list(string)
  default     = ["qwen3:8b", "qwen3:4b-instruct"]
}

resource "terraform_data" "coding_agents" {
  count      = var.run_coding_agents ? 1 : 0
  depends_on = [terraform_data.ollama]

  # Re-run when the deployment is replaced or the models change, not on every apply.
  triggers_replace = [module.demo.chart_values, var.coding_agent_models]

  provisioner "local-exec" {
    working_dir = "${path.module}/coding-agents"
    command     = "nohup ./run-all.sh > run-all.log 2>&1 &"
    environment = {
      KUBE_CONTEXT = var.kube_context
      KUBECONFIG   = pathexpand(var.kubeconfig_path)
      MODELS       = join(" ", var.coding_agent_models)
      OLLAMA_URL   = replace(var.ollama_base_url, "/\\/$/", "")
    }
  }
}
