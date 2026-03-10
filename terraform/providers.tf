# Providers use the current kubeconfig context by default.
# Override with KUBE_CONFIG_PATH or KUBE_CONTEXT env vars if needed.

provider "kubernetes" {
  config_path    = var.kubeconfig_path
  config_context = var.kubeconfig_context
}

provider "helm" {
  kubernetes {
    config_path    = var.kubeconfig_path
    config_context = var.kubeconfig_context
  }
}
