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
  variables {
    retool_services = { retool_namespace = "acme-retool", app_hostnames_enabled = true }
  }

  assert {
    condition     = length(google_compute_security_policy.ingress) == 0 && output.security_policy_name == null
    error_message = "A null lb_ingress_cidr_blocks should create no policy."
  }

  assert {
    condition = length([
      for manifest in yamldecode(helm_release.apps_routes[0].values[0]).manifests : manifest
      if manifest.kind == "GCPBackendPolicy"
    ]) == 0
    error_message = "A null lb_ingress_cidr_blocks should attach no policy."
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
    condition     = output.security_policy_name == "acme-ingress" && output.outputs.security_policy_name == "acme-ingress"
    error_message = "The module should export the policy name for retool-helm."
  }

  assert {
    condition = {
      for manifest in yamldecode(helm_release.apps_routes[0].values[0]).manifests :
      manifest.spec.targetRef.name => manifest.spec.default.securityPolicy
      if manifest.kind == "GCPBackendPolicy"
      } == {
      "retool-app-serving-layer"   = "acme-ingress"
      "retool-agent-sandbox-proxy" = "acme-ingress"
    }
    error_message = "The policy should cover both app hostname Services."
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
