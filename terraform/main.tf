# ============================================================
# Main Terraform configuration
# Deploys user-service and Kong (with WAF) via Helm releases
# ============================================================

# ---------- Namespace ----------
resource "kubernetes_namespace" "app" {
  count = var.namespace != "default" ? 1 : 0

  metadata {
    name = var.namespace
  }
}

# ---------- Helm Release: user-service ----------
resource "helm_release" "user_service" {
  name      = "user-service"
  namespace = var.namespace
  chart     = "${path.module}/../helm/user-service"

  set {
    name  = "image.repository"
    value = var.user_service_image_repo
  }

  set {
    name  = "image.tag"
    value = var.user_service_image_tag
  }

  set {
    name  = "image.pullPolicy"
    value = var.user_service_image_pull_policy
  }

  set_sensitive {
    name  = "env.jwtSecret"
    value = var.jwt_secret
  }

  set {
    name  = "env.jwtExpirySeconds"
    value = tostring(var.jwt_expiry_seconds)
  }

  set {
    name  = "service.port"
    value = tostring(var.user_service_port)
  }

  set {
    name  = "persistence.enabled"
    value = tostring(var.persistence_enabled)
  }

  set {
    name  = "persistence.size"
    value = var.persistence_size
  }

  depends_on = [kubernetes_namespace.app]
}

# ---------- Helm Release: Kong + WAF ----------
resource "helm_release" "kong" {
  name      = "kong"
  namespace = var.namespace
  chart     = "${path.module}/../helm/kong"

  set_sensitive {
    name  = "jwt.secret"
    value = var.jwt_secret
  }

  set {
    name  = "userService.host"
    value = "user-service"
  }

  set {
    name  = "userService.port"
    value = tostring(var.user_service_port)
  }

  set {
    name  = "image.repository"
    value = var.kong_image_repo
  }

  set {
    name  = "image.tag"
    value = var.kong_image_tag
  }

  set {
    name  = "proxy.httpPort"
    value = tostring(var.kong_proxy_port)
  }

  set {
    name  = "rateLimit.minute"
    value = tostring(var.rate_limit_per_minute)
  }

  # IP restriction allow-list
  dynamic "set" {
    for_each = var.allowed_cidrs
    content {
      name  = "allowedCIDRs[${set.key}]"
      value = set.value
    }
  }

  set {
    name  = "waf.enabled"
    value = tostring(var.waf_enabled)
  }

  set {
    name  = "waf.service.nodePort"
    value = tostring(var.waf_node_port)
  }

  depends_on = [helm_release.user_service]
}
