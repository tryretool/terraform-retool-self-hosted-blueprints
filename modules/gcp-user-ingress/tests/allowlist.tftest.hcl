mock_provider "google" {
  mock_resource "google_certificate_manager_dns_authorization" {
    defaults = {
      dns_resource_record = [{
        name = "_acme-challenge.retool.example.com."
        type = "CNAME"
        data = "example.authorize.certificatemanager.goog."
      }]
    }
  }

  mock_resource "google_service_account" {
    defaults = {
      name   = "projects/example/serviceAccounts/external-dns@example.iam.gserviceaccount.com"
      email  = "external-dns@example.iam.gserviceaccount.com"
      member = "serviceAccount:external-dns@example.iam.gserviceaccount.com"
    }
  }
}

mock_provider "helm" {}

variables {
  prefix      = "acme"
  project_id  = "example"
  region      = "us-central1"
  domain_name = "retool.example.com"
}

run "null_allows_any_source" {
  assert {
    condition     = length(google_compute_security_policy.ingress) == 0 && length(helm_release.backend_policies) == 0
    error_message = "A null lb_ingress_cidr_blocks should create no policy."
  }
}

run "cidrs_are_chunked_ten_per_rule" {
  variables {
    lb_ingress_cidr_blocks = [for i in range(12) : "10.0.${i}.0/24"]
    retool_services        = { retool_namespace = "acme-retool", app_hostnames_enabled = true }
  }

  assert {
    condition     = length(google_compute_security_policy.ingress[0].rule) == 3
    error_message = "12 CIDRs should make two allow rules plus the default deny rule."
  }

  assert {
    condition = toset([
      for manifest in yamldecode(helm_release.backend_policies[0].values[0]).manifests : manifest.spec.targetRef.name
      ]) == toset([
      "retool",
      "retool-multiplayer-ws",
      "retool-agent-sandbox-proxy",
      "retool-mcp",
      "retool-backend-internal",
      "retool-app-serving-layer",
    ])
    error_message = "The policy should cover every Service the Gateway routes to."
  }

  assert {
    condition = alltrue([
      for manifest in yamldecode(helm_release.backend_policies[0].values[0]).manifests : manifest.spec.default.securityPolicy == "acme-ingress"
    ])
    error_message = "Every GCPBackendPolicy should attach the acme-ingress policy."
  }

  assert {
    condition     = helm_release.backend_policies[0].namespace == "acme-retool"
    error_message = "The GCPBackendPolicies belong in the Retool namespace."
  }
}

run "empty_list_denies_every_source" {
  variables {
    lb_ingress_cidr_blocks = []
  }

  assert {
    condition     = length(google_compute_security_policy.ingress[0].rule) == 1
    error_message = "An empty list should leave only the default deny rule."
  }
}

run "invalid_cidr_is_rejected" {
  command = plan

  variables {
    lb_ingress_cidr_blocks = ["not-a-cidr"]
  }

  expect_failures = [var.lb_ingress_cidr_blocks]
}
