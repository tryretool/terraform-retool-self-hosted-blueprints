## `gcp-user-ingress` module

This is a Terraform module which provides the recommended user-facing (ingress) networking stack for production Retool deployments on GCP.

* Creates a Cloud DNS managed zone at the given domain name (`var.domain_name`)
* Creates a Google-managed certificate with DNS authorization
* Creates a GKE Gateway with HTTPS listener and HTTP-to-HTTPS redirect
* Installs [external-dns](https://github.com/kubernetes-sigs/external-dns) for automatic DNS record management

### Restricting inbound access (allowlist)

Use `lb_ingress_cidr_blocks` to let only approved networks reach Retool:

```hcl
module "user-ingress" {
  # ...
  lb_ingress_cidr_blocks = ["203.0.113.0/24", "198.51.100.10/32"]
}
```

The module creates a Cloud Armor security policy named `<prefix>-ingress` that
allows those CIDRs and answers every other source with a 403. A
`GCPBackendPolicy` attaches it to each Service the Gateway routes to: the Retool
Service, its multiplayer, agent sandbox proxy, MCP and backend-internal
Services, and the app hostname Services. GKE attaches only the oldest
`GCPBackendPolicy` on a Service, so these must be the only ones on them.

Each policy counts against the project's Cloud Armor security policy quota.
Leave `lb_ingress_cidr_blocks` as `null` (default) to allow any source.

### App hostnames

When `enable_app_hostnames` is on in the `*-retool-services` module, this module
adds the certificate, DNS records and routes for `*.apps.<domain_name>` and
`*.sandboxes.apps.<domain_name>`. Pass
`retool_services = module.retool-services.outputs` so it can read the setting.
See [App hostnames](../../README.md#app-hostnames) in the root README.

> [!NOTE] This module is intended to be used in conjunction with the other GCP-specific modules in [`retool-self-hosted-blueprints`](https://github.com/tryretool/retool-self-hosted-blueprints). See the [usage examples](https://github.com/tryretool/retool-self-hosted-blueprints/tree/main/examples) for references on how to use this module.
