variable "kubeconfig_path" {
  description = "Kubeconfig that holds the kind cluster."
  type        = string
  default     = "~/.kube/config"
}

variable "kube_context" {
  description = "Kubeconfig context of the kind cluster, kind-<cluster name>."
  type        = string
  default     = "kind-touchline"
}

variable "ollama_base_url" {
  description = "Ollama address as the pods see it. Docker Desktop resolves host.docker.internal to the host; on Linux use the kind network gateway address."
  type        = string
  default     = "http://host.docker.internal:11434"
}

variable "ollama_models" {
  description = "Model key (haiku, sonnet) => Ollama model tag. The small model takes the many short calls, so the default splits them across qwen3:4b-instruct and qwen3:8b. Pull each with `ollama pull`; the model must support tool calling."
  type        = map(string)
  default = {
    haiku  = "qwen3:4b-instruct"
    sonnet = "qwen3:8b"
  }
}

variable "ollama_pricing" {
  description = "Ollama model tag => notional USD per million tokens, used by the cost panels and the load generator budget. Local inference has no list price. A tag without an entry uses the Haiku-equivalent 1.10 input and 5.50 output. Not a bill."
  type = map(object({
    input_per_million  = number
    output_per_million = number
  }))
  default = {}
}

variable "images" {
  description = "Image registry, name prefix and tag. The published images do not include the Ollama backend yet, so the default is a local build loaded into kind: `docker build -t local/gc-agento11y-agents:dev -f apps/agents/Dockerfile apps`, then import it (docs/local-kind.md). Set to null to use the published release images once one includes the Ollama backend."
  type = object({
    registry    = string
    name_prefix = string
    tag         = string
  })
  default = {
    registry    = "local"
    name_prefix = "gc-agento11y-"
    tag         = "dev"
  }
}

# --- Grafana Cloud (all three tokens are sensitive; set them in terraform.tfvars or TF_VAR_*) ----

variable "grafana_cloud_stack_slug" {
  description = "Slug of the Grafana Cloud stack, the <slug> in https://<slug>.grafana.net."
  type        = string
}

variable "grafana_stack_url" {
  description = "Stack URL, e.g. https://<slug>.grafana.net."
  type        = string
}

variable "grafana_cloud_access_policy_token" {
  description = "Cloud access policy token for the grafana.cloud alias (see docs/prerequisites.md for scopes)."
  type        = string
  sensitive   = true
}

variable "grafana_frontend_o11y_api_access_token" {
  description = "Cloud access policy token with the Frontend Observability scopes. Only needed when frontend_observability_enabled."
  type        = string
  sensitive   = true
  default     = null
}

variable "grafana_stack_service_account_token" {
  description = "Admin service account token on the stack, for the grafana.stack alias."
  type        = string
  sensitive   = true
}

variable "traffic_enabled" {
  description = "Master switch for synthetic traffic. A local model is slow, so false leaves everything deployed but idle."
  type        = bool
  default     = true
}

variable "frontend_observability_enabled" {
  description = "Create the Frontend Observability app and instrument the site with Faro."
  type        = bool
  default     = false
}

variable "manage_app_observability" {
  description = "Let Terraform manage the stack's Application Observability settings."
  type        = bool
  default     = false
}
