locals {
  outputs = {
    app_hostnames_enabled = local.app_hostnames_enabled
    ingress_mode          = "gke-gateway-controller"
    static_ip_address     = google_compute_global_address.main.address
    zone_id               = google_dns_managed_zone.main.id
    zone_dns_name         = google_dns_managed_zone.main.dns_name
    zone_name             = google_dns_managed_zone.main.name
    zone_name_servers     = google_dns_managed_zone.main.name_servers
    cert_map_name         = google_certificate_manager_certificate_map.main.name
    gateway_name          = "retool"
    gateway_section_name  = "https"
    security_policy_name  = local.lb_allowlist_enabled ? google_compute_security_policy.ingress[0].name : null
  }
}

output "ingress_mode" {
  description = "How Retool traffic reaches the cluster. \"gke-gateway-controller\" tells retool-helm to disable the chart Ingress and emit a Gateway API HTTPRoute attached to this module's Gateway."
  value       = local.outputs.ingress_mode
}

output "app_hostnames_enabled" {
  description = "Whether this module created the certificates, DNS records and routes for the R² app and sandbox hostnames. retool-helm refuses to turn the hostnames on without them."
  value       = local.outputs.app_hostnames_enabled
}

output "static_ip_address" {
  description = "Reserved static public IP address claimed by the Gateway. external-dns creates the A record pointing here once the Gateway HTTPRoute is programmed."
  value       = local.outputs.static_ip_address
}

output "zone_id" {
  description = "Cloud DNS managed zone ID."
  value       = local.outputs.zone_id
}

output "zone_dns_name" {
  description = "Domain name specified for the Cloud DNS zone."
  value       = local.outputs.zone_dns_name
}

output "zone_name" {
  description = "Name specified for the Cloud DNS zone."
  value       = local.outputs.zone_name
}

output "zone_name_servers" {
  description = "Name servers for the Cloud DNS zone. Delegate these at your registrar so the domain resolves correctly and Certificate Manager DNS authorization can validate."
  value       = local.outputs.zone_name_servers
}

output "cert_map_name" {
  description = "Certificate Manager certificate map name attached to the Gateway."
  value       = local.outputs.cert_map_name
}

output "gateway_name" {
  description = "Name of the K8s Gateway resource. Use this in the retool-helm httpRoute.parentRefs[].name value."
  value       = local.outputs.gateway_name
}

output "gateway_section_name" {
  description = "Listener section on the Gateway that HTTPRoutes should attach to (\"https\")."
  value       = local.outputs.gateway_section_name
}

output "security_policy_name" {
  description = "Cloud Armor security policy that lb_ingress_cidr_blocks creates, or null. retool-helm attaches it to the Services behind the chart's HTTPRoutes."
  value       = local.outputs.security_policy_name
}

output "outputs" {
  value       = local.outputs
  description = "Structured user-ingress outputs for composition with downstream modules."
}
