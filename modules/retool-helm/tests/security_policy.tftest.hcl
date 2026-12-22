mock_provider "helm" {}

variables {
  retool_helm_name          = "retool"
  retool_helm_chart_version = "6.14.9"
  domain_name               = "retool.example.com"
  user_ingress = {
    ingress_mode         = "gke-gateway-controller"
    gateway_name         = "retool"
    gateway_section_name = "https"
    security_policy_name = "acme-ingress"
  }
}

run "policy_is_passed_to_the_chart" {
  assert {
    condition = anytrue([
      for values in helm_release.retool.values :
      try(yamldecode(values).httpRoute.gcpBackendPolicy.securityPolicy, null) == "acme-ingress"
    ])
    error_message = "The chart should get httpRoute.gcpBackendPolicy.securityPolicy."
  }
}

run "no_policy_sets_no_value" {
  variables {
    user_ingress = {
      ingress_mode         = "gke-gateway-controller"
      gateway_name         = "retool"
      gateway_section_name = "https"
    }
  }

  assert {
    condition = alltrue([
      for values in helm_release.retool.values :
      try(yamldecode(values).httpRoute.gcpBackendPolicy, null) == null
    ])
    error_message = "Without a policy the chart values should leave gcpBackendPolicy out."
  }
}

run "older_chart_is_rejected" {
  command = plan

  variables {
    retool_helm_chart_version = "6.14.8"
  }

  expect_failures = [helm_release.retool]
}
