# ---------- Kubeconfig ----------
variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "~/.kube/config"
}

variable "kubeconfig_context" {
  description = "Kubeconfig context to use"
  type        = string
  default     = "kind-kong-assignment4"
}

# ---------- Namespace ----------
variable "namespace" {
  description = "Kubernetes namespace for all resources"
  type        = string
  default     = "default"
}

# ---------- JWT ----------
variable "jwt_secret" {
  description = "Shared JWT signing secret (used by both user-service and Kong)"
  type        = string
  sensitive   = true
}

variable "jwt_expiry_seconds" {
  description = "JWT token expiry in seconds"
  type        = number
  default     = 1800
}

# ---------- User-service image ----------
variable "user_service_image_repo" {
  description = "Docker image repository for user-service"
  type        = string
  default     = "user-service"
}

variable "user_service_image_tag" {
  description = "Docker image tag for user-service"
  type        = string
  default     = "latest"
}

variable "user_service_image_pull_policy" {
  description = "Image pull policy for user-service"
  type        = string
  default     = "Never"
}

variable "user_service_port" {
  description = "ClusterIP service port for user-service"
  type        = number
  default     = 80
}

# ---------- Kong ----------
variable "kong_image_repo" {
  description = "Kong Docker image repository"
  type        = string
  default     = "kong"
}

variable "kong_image_tag" {
  description = "Kong Docker image tag"
  type        = string
  default     = "3.6"
}

variable "kong_proxy_port" {
  description = "Kong proxy service port"
  type        = number
  default     = 8000
}

# ---------- Security ----------
variable "allowed_cidrs" {
  description = "List of CIDRs allowed by Kong IP restriction plugin"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "rate_limit_per_minute" {
  description = "Rate limit: max requests per minute per IP"
  type        = number
  default     = 10
}

# ---------- WAF ----------
variable "waf_enabled" {
  description = "Enable NGINX + ModSecurity WAF in front of Kong"
  type        = bool
  default     = true
}

variable "waf_node_port" {
  description = "NodePort for WAF service"
  type        = number
  default     = 30080
}

# ---------- Persistence ----------
variable "persistence_enabled" {
  description = "Enable PVC for SQLite persistence"
  type        = bool
  default     = true
}

variable "persistence_size" {
  description = "PVC size for SQLite"
  type        = string
  default     = "256Mi"
}
