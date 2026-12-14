# Provider configuration lives here, in the consumer. The module reads aws, kubernetes, helm,
# grafana.cloud and grafana.stack as passed in below.

# model_backend = "ollama" creates no AWS resources. The module still reads three account lookups,
# so the provider is configured offline: placeholder keys, no STS or metadata calls. No AWS account
# or credential is needed.
provider "aws" {
  region                      = "eu-west-1"
  access_key                  = "offline"
  secret_key                  = "offline"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

provider "kubernetes" {
  config_path    = var.kubeconfig_path
  config_context = var.kube_context
}

# Helm provider v3: kubernetes is an attribute, not a block.
provider "helm" {
  kubernetes = {
    config_path    = var.kubeconfig_path
    config_context = var.kube_context
  }
}

provider "grafana" {
  alias = "cloud"

  cloud_access_policy_token      = var.grafana_cloud_access_policy_token
  frontend_o11y_api_access_token = var.grafana_frontend_o11y_api_access_token
}

provider "grafana" {
  alias = "stack"

  url      = var.grafana_stack_url
  auth     = var.grafana_stack_service_account_token
  stack_id = data.grafana_cloud_stack.this.id
}

data "grafana_cloud_stack" "this" {
  provider = grafana.cloud
  slug     = var.grafana_cloud_stack_slug
}
