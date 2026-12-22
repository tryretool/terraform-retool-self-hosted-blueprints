locals {
  lb_allowlist_enabled = var.lb_ingress_cidr_blocks != null

  # The Services behind the chart's HTTPRoute and the app hostname routes.
  lb_backend_services = distinct(concat(
    [
      var.retool_service_name,
      "${var.retool_service_name}-multiplayer-ws",
      "${var.retool_service_name}-agent-sandbox-proxy",
      "${var.retool_service_name}-mcp",
      "${var.retool_service_name}-backend-internal",
    ],
    [for backend in local.apps_backends : backend.name],
  ))
}

resource "google_compute_security_policy" "ingress" {
  count = local.lb_allowlist_enabled ? 1 : 0

  name        = "${var.prefix}-ingress"
  project     = var.project_id
  description = "Sources allowed to reach Retool through the load balancer"

  # A Cloud Armor rule matches at most 10 source ranges.
  dynamic "rule" {
    for_each = chunklist(coalesce(var.lb_ingress_cidr_blocks, []), 10)
    content {
      action   = "allow"
      priority = 1000 + rule.key
      match {
        versioned_expr = "SRC_IPS_V1"
        config {
          src_ip_ranges = rule.value
        }
      }
    }
  }

  rule {
    action      = "deny(403)"
    priority    = 2147483647
    description = "Default rule"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
  }

  depends_on = [google_project_service.compute]
}

# GKE attaches the policy to each Service once it exists.
resource "helm_release" "backend_policies" {
  count = local.lb_allowlist_enabled ? 1 : 0

  name      = "${var.prefix}-backend-policies"
  namespace = local.retool_namespace
  chart     = "${path.module}/chart"

  values = [yamlencode({
    manifests = [
      for service in local.lb_backend_services : {
        apiVersion = "networking.gke.io/v1"
        kind       = "GCPBackendPolicy"
        metadata = {
          name = service
        }
        spec = {
          default = {
            securityPolicy = google_compute_security_policy.ingress[0].name
          }
          targetRef = {
            group = ""
            kind  = "Service"
            name  = service
          }
        }
      }
    ]
  })]
}
