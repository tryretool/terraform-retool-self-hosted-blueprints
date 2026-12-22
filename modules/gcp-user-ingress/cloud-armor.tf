locals {
  lb_allowlist_enabled = var.lb_ingress_cidr_blocks != null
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
