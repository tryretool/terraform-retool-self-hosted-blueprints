variable "prefix" {
  type        = string
  description = "Prefix for resource names."
}

variable "project_id" {
  type        = string
  description = "GCP project ID."
}

variable "region" {
  type        = string
  description = "GCP region."
}

variable "domain_name" {
  type        = string
  description = "Domain name for the Retool deployment (e.g. \"retool.example.com\"). Used for the Cloud DNS zone, Certificate Manager certificate, and Gateway routing."
}

variable "retool_services" {
  type = object({
    retool_namespace      = optional(string)
    app_hostnames_enabled = optional(bool, false)
  })
  default     = null
  description = "Retool-services outputs (e.g. module.retool-services.outputs). The Gateway, HTTPRoute, HealthCheckPolicy and external-dns are all created in retool_namespace, beside the Retool Service. When null, falls back to \"<prefix>-retool\"."
}

variable "retool_service_name" {
  type        = string
  description = "Name of the Kubernetes Service fronting Retool pods: the retool-helm release name, or \"<release>-retool\" when the release name doesn't contain \"retool\". The R² app and sandbox routes point at the Services named after it."
  default     = "retool"
}

variable "enable_external_dns" {
  type        = bool
  default     = true
  description = "Whether to install external-dns. Disable in shared clusters that already run it (the Cloud DNS zone and Gateway are still created; you must point your existing external-dns at the zone)."
}

variable "default_tags" {
  type        = map(string)
  default     = { "service" = "retool" }
  description = "Default labels applied to all resources. Merged with var.tags (tags take precedence)."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Labels applied to GCP resources."
}

variable "external_dns_chart" {
  type = object({
    repository = optional(string, "https://kubernetes-sigs.github.io/external-dns/")
    # AUTOUPDATE: external-dns-chart 1.x.x
    version          = optional(string, "1.21.1")
    image_repository = optional(string, "registry.k8s.io/external-dns/external-dns")
    # AUTOUPDATE: external-dns-image 0.x.x
    image_tag = optional(string, "v0.21.0")
  })
  default     = {}
  description = "Where to fetch the ExternalDNS chart and image. Defaults to upstream. Override to serve both from a private registry, which GCP Marketplace requires and restricted-egress installs need. Use an oci:// URL for repository when the chart lives in an OCI registry. Note the chart and app versions differ (chart 1.21.1 ships app v0.21.0), and that the two move together: an override that bumps version should bump image_tag to match."
}

# Pod scheduling — applied to every pod this module schedules via Helm. In a
# shared cluster with dedicated/labelled/tainted node pools, set these so the
# pods land on (and tolerate) the right nodes. See local.pod_scheduling in
# pod-scheduling.tf for how they are merged into each chart's values.
variable "pod_node_selector" {
  type        = map(string)
  default     = {}
  description = "nodeSelector applied to every pod this module schedules (all Helm charts/components). Empty = unset (chart defaults apply)."
}

variable "pod_tolerations" {
  # A list of Kubernetes toleration objects (key/operator/value/effect/tolerationSeconds),
  # passed verbatim into Helm values. Typed `any` to avoid rendering omitted fields as null.
  type        = any
  default     = []
  description = "Tolerations applied to every pod this module schedules. A list of Kubernetes toleration objects. Empty = unset."
}

variable "lb_ingress_cidr_blocks" {
  type        = list(string)
  description = <<-EOT
    CIDRs allowed to reach Retool through the load balancer, enforced by a
    Cloud Armor policy on every backend the Gateway routes to. Other sources
    get a 403.

    When null (default), any source is allowed.
  EOT
  default     = null

  validation {
    condition     = alltrue([for cidr in coalesce(var.lb_ingress_cidr_blocks, []) : can(cidrhost(cidr, 0))])
    error_message = "Each entry in lb_ingress_cidr_blocks must be a CIDR, such as 203.0.113.0/24."
  }
}
