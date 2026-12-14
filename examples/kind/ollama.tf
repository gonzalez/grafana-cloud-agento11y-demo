# Optional: run the host's Ollama with settings tuned for a laptop and pull the models, so the
# server does not have to be started by hand (see docs/local-kind.md). It restarts a server this
# module started or the Homebrew service, never one it did not start. Re-applying with changed
# settings restarts Ollama, which interrupts requests in flight.
variable "manage_ollama" {
  description = "Start the host's Ollama with ollama_server settings and pull the models."
  type        = bool
  default     = false
}

variable "ollama_server" {
  description = "Ollama server settings. Flash attention and a quantized KV cache cut memory and speed up long prompts, keep_alive -1 stops idle unloading, and two loaded models avoid swapping. context_length 32768 is only needed by the coding agents; use null for Ollama's default when you do not run them."
  type = object({
    host              = optional(string, "0.0.0.0:11434")
    flash_attention   = optional(bool, true)
    kv_cache_type     = optional(string, "q8_0")
    keep_alive        = optional(string, "-1")
    max_loaded_models = optional(number, 2)
    context_length    = optional(number, 32768)
  })
  default = {}
  validation {
    condition     = contains(["f16", "q8_0", "q4_0"], var.ollama_server.kv_cache_type)
    error_message = "kv_cache_type must be f16, q8_0 or q4_0."
  }
}

locals {
  ollama_pull_models = distinct(concat(values(var.ollama_models), var.run_coding_agents ? var.coding_agent_models : []))
  ollama_env = { for k, v in {
    OLLAMA_HOST              = var.ollama_server.host
    OLLAMA_FLASH_ATTENTION   = var.ollama_server.flash_attention ? "1" : "0"
    OLLAMA_KV_CACHE_TYPE     = var.ollama_server.kv_cache_type
    OLLAMA_KEEP_ALIVE        = var.ollama_server.keep_alive
    OLLAMA_MAX_LOADED_MODELS = tostring(var.ollama_server.max_loaded_models)
    OLLAMA_CONTEXT_LENGTH    = var.ollama_server.context_length == null ? null : tostring(var.ollama_server.context_length)
  } : k => v if v != null }
}

resource "terraform_data" "ollama" {
  count = var.manage_ollama ? 1 : 0

  triggers_replace = [local.ollama_env, local.ollama_pull_models]

  provisioner "local-exec" {
    command     = "${path.module}/ollama/serve.sh"
    environment = merge(local.ollama_env, { MODELS = join(" ", local.ollama_pull_models) })
  }
}
