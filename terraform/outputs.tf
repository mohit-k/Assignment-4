output "namespace" {
  description = "Kubernetes namespace where resources are deployed"
  value       = var.namespace
}

output "user_service_release" {
  description = "Helm release name for user-service"
  value       = helm_release.user_service.name
}

output "kong_release" {
  description = "Helm release name for Kong"
  value       = helm_release.kong.name
}

output "access_instructions" {
  description = "How to access the platform after deployment"
  value       = <<-EOT
    ===== Access Instructions =====

    1. Port-forward the WAF service (entry point):
       kubectl port-forward svc/kong-waf 8080:80

    2. Test endpoints:
       curl http://localhost:8080/health
       curl -X POST http://localhost:8080/login -H "Content-Type: application/json" -d '{"username":"demo","password":"demo123"}'

    WAF NodePort (if using kind with extraPortMappings): ${var.waf_node_port}
  EOT
}
