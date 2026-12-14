module "demo" {
  # Pin a release tag when consuming from git:
  # source = "github.com/rknightion/grafana-cloud-agento11y-demo//terraform?ref=vX.Y.Z"
  source = "../../terraform"

  providers = {
    aws           = aws
    kubernetes    = kubernetes
    helm          = helm
    grafana.cloud = grafana.cloud
    grafana.stack = grafana.stack
  }

  # Local deployment: Ollama instead of Bedrock, and none of the AWS-only features.
  model_backend                      = "ollama"
  ollama_base_url                    = var.ollama_base_url
  ollama_models                      = var.ollama_models
  ollama_pricing                     = var.ollama_pricing
  agent_host_enabled                 = false
  bedrock_invocation_logging_enabled = false
  bedrock_metric_stream_enabled      = false

  # Only used for EKS Pod Identity, which the Ollama backend does not create.
  cluster_name             = var.kube_context
  grafana_cloud_stack_slug = var.grafana_cloud_stack_slug

  frontend_observability_enabled = var.frontend_observability_enabled
  manage_app_observability       = var.manage_app_observability

  images = var.images == null ? {} : var.images

  traffic_enabled  = var.traffic_enabled
  deploy_workloads = true
}
