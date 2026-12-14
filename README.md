# CATO TENANT CONFIG Terraform module

Terraform module which builds an entire Cato Networks tenant from a committed
`config_data/` export — account-level dependencies, sites, app connectors,
private apps, groups, and all 18 bulk policy families — in a single state with
one `terraform apply`. It wraps the `socket-bulk-sites` module and the eighteen
`catonetworks/bulk-*/cato` policy modules and adds native resources for the
object types that have no bulk module.

Point the module at a folder of default-named JSON files (`config_dir`) and/or
at individual files (`config_files`). Any config type whose file is missing is
simply skipped — deploy one, several, or all types.

## NOTE

- **Config resolution is three-state per type.** For each type, `config_files[<type>]`
  wins if the key is present (a path, or `null` to **skip** the type even when
  `config_dir` holds its default file); otherwise it falls back to
  `config_dir/<default filename>`; a type with no resolved/existing file creates
  no resources and its submodule is `count = 0`. See the `config_present` /
  `config_paths` outputs to confirm what was deployed.
- **This module declares no `provider` block.** Configure the `cato` provider in
  your root and it is inherited. Auth via a catocli profile or `CATO_*` env vars.
- **SCIM first.** Several policy families resolve `user` / `usersGroup` names at
  apply time, and the SCIM import is create-only — replicate users/groups into a
  purged/empty target *before* applying.
- **Secrets never live in `config_data`.** Supply webhook auth via
  `webhook_secrets` and Wi-Fi PSKs via `wifi_ssid_passkeys` (gitignored
  `*.tfvars`). A webhook without a secret gets an interim placeholder header.

## Usage

```hcl
terraform {
  required_providers {
    cato = {
      source  = "catonetworks/cato"
      version = ">= 2.0.1"
    }
  }
}

variable "cato_profile" { default = null }

provider "cato" {
  profile = var.cato_profile
}

module "tenant_config" {
  source  = "catonetworks/tenant-config/cato"
  version = "0.1.0"

  # Read every default-named JSON present in this folder.
  config_dir = "${path.module}/config_data"

  # Optional per-type overrides: explicit path, or null to skip a type.
  config_files = {
    # wf_rules     = null                          # don't manage WAN Firewall here
    # socket_sites = "/abs/path/other_sites.json"  # read socket sites from elsewhere
  }

  # Secrets (set in a gitignored *.tfvars; never in config_data)
  webhook_secrets    = {}
  wifi_ssid_passkeys = {}
}

# Example output: which config types were deployed on this target.
output "config_present" {
  value = module.tenant_config.config_present
}
```

## config_data filenames

`config_dir` expects the default filenames `catocli export` writes. The canonical
type keys for `config_files` and the files they map to:

| Tier | Type keys → file |
| --- | --- |
| 0 — dependencies | `global_ip_ranges`, `custom_applications`, `fqdn_containers`, `ip_range_containers`, `mailing_lists`, `webhooks`, `subscription_groups`, `dhcp_relay_groups`, `allocated_ips` → `<key>.json` |
| 1 — configs | `socket_sites`, `vsocket_sites`, `ipsec_sites`, `static_hosts`, `interconnect_sites`, `app_connectors`, `private_applications`, `groups` → `<key>.json` |
| 2 — policies | `ao_rules`, `amfh_rules`, `atr_rules`, `apc_rules`, `cc_rules`, `dia_rules`, `ifw_rules`, `lan_fw_rules`, `pa_rules`, `rpf_rules`, `ssia_rules`, `swp_rules`, `sb_rules`, `st_rules`, `ts_rules`, `tls_rules`, `wf_rules`, `wnw_rules` → `all_<fam>_rules_and_sections.json` |

## Two ways to supply config

**(a) Single folder — `config_dir`.** Point at one folder holding the
default-named exports and the module reads whichever of them are present:

```hcl
module "tenant_config" {
  source  = "catonetworks/tenant-config/cato"
  version = "0.1.0"

  config_dir = "${path.module}/config_data"
}
```

This is the common case and the one shown under [Usage](#usage) above.

**(b) Explicit per-type map — `config_files`.** For reference deployments,
testing, or any time you want every JSON path spelled out (so each type can
be independently repointed at a different dataset, or disabled with `null`,
without touching `config_dir`), enumerate every canonical key explicitly.
`config_dir` can still be left set as a fallback for any key you omit; keys
you do list always win over it:

```hcl
module "tenant_config" {
  source  = "catonetworks/tenant-config/cato"
  version = "0.1.0"

  # Fallback for any type not explicitly listed below.
  config_dir = "${path.module}/config_data"

  config_files = {
    # Tier 0 -- dependencies
    global_ip_ranges    = "${path.module}/config_data/global_ip_ranges.json"
    custom_applications = "${path.module}/config_data/custom_applications.json"
    fqdn_containers     = "${path.module}/config_data/fqdn_containers.json"
    ip_range_containers = "${path.module}/config_data/ip_range_containers.json"
    mailing_lists       = "${path.module}/config_data/mailing_lists.json"
    webhooks            = "${path.module}/config_data/webhooks.json"
    subscription_groups = "${path.module}/config_data/subscription_groups.json"
    dhcp_relay_groups   = "${path.module}/config_data/dhcp_relay_groups.json"
    allocated_ips       = "${path.module}/config_data/allocated_ips.json"
    # Tier 1 -- configs
    socket_sites         = "${path.module}/config_data/socket_sites.json"
    vsocket_sites        = "${path.module}/config_data/vsocket_sites.json"
    ipsec_sites          = "${path.module}/config_data/ipsec_sites.json"
    static_hosts         = "${path.module}/config_data/static_hosts.json"
    interconnect_sites   = "${path.module}/config_data/interconnect_sites.json"
    app_connectors       = "${path.module}/config_data/app_connectors.json"
    private_applications = "${path.module}/config_data/private_applications.json"
    groups               = "${path.module}/config_data/groups.json"
    # Tier 2 -- policy families
    ao_rules     = "${path.module}/config_data/all_ao_rules_and_sections.json"
    amfh_rules   = "${path.module}/config_data/all_amfh_rules_and_sections.json"
    atr_rules    = "${path.module}/config_data/all_atr_rules_and_sections.json"
    apc_rules    = "${path.module}/config_data/all_apc_rules_and_sections.json"
    cc_rules     = "${path.module}/config_data/all_cc_rules_and_sections.json"
    dia_rules    = "${path.module}/config_data/all_dia_rules_and_sections.json"
    ifw_rules    = "${path.module}/config_data/all_ifw_rules_and_sections.json"
    lan_fw_rules = "${path.module}/config_data/all_lan_fw_rules_and_sections.json"
    pa_rules     = "${path.module}/config_data/all_pa_rules_and_sections.json"
    rpf_rules    = "${path.module}/config_data/all_rpf_rules_and_sections.json"
    ssia_rules   = "${path.module}/config_data/all_ssia_rules_and_sections.json"
    swp_rules    = "${path.module}/config_data/all_swp_rules_and_sections.json"
    sb_rules     = "${path.module}/config_data/all_sb_rules_and_sections.json"
    st_rules     = "${path.module}/config_data/all_st_rules_and_sections.json"
    ts_rules     = "${path.module}/config_data/all_ts_rules_and_sections.json"
    tls_rules    = "${path.module}/config_data/all_tls_rules_and_sections.json"
    wf_rules     = null # e.g. skip WAN Firewall on this target
    wnw_rules    = "${path.module}/config_data/all_wnw_rules_and_sections.json"
  }
}
```

## Submodules

Sites use the socket-bulk-sites module; each policy family is a dedicated bulk
module. All are published on the Terraform Registry:

| Family | Registry module |
| --- | --- |
| Socket sites | [catonetworks/socket-bulk-sites/cato](https://registry.terraform.io/modules/catonetworks/socket-bulk-sites/cato) |
| Always-On | [catonetworks/bulk-ao-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-ao-rules/cato) |
| Anti-Malware File Hash | [catonetworks/bulk-amfh-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-amfh-rules/cato) |
| App Tenant Restriction | [catonetworks/bulk-atr-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-atr-rules/cato) |
| Application Control | [catonetworks/bulk-app-control-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-app-control-rules/cato) |
| Client Connectivity | [catonetworks/bulk-cc-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-cc-rules/cato) |
| Dynamic IP Allocation | [catonetworks/bulk-dia-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-dia-rules/cato) |
| Internet Firewall | [catonetworks/bulk-if-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-if-rules/cato) |
| LAN Firewall | [catonetworks/bulk-lan-fw-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-lan-fw-rules/cato) |
| Private Access | [catonetworks/bulk-private-access/cato](https://registry.terraform.io/modules/catonetworks/bulk-private-access/cato) |
| Remote Port Forward | [catonetworks/bulk-rpf-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-rpf-rules/cato) |
| SDP Static IP Allocation | [catonetworks/bulk-ssia-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-ssia-rules/cato) |
| Site Web Proxy | [catonetworks/bulk-swp-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-swp-rules/cato) |
| Socket Bypass | [catonetworks/bulk-sb-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-sb-rules/cato) |
| Split Tunnel | [catonetworks/bulk-st-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-st-rules/cato) |
| Terminal Server | [catonetworks/bulk-ts-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-ts-rules/cato) |
| TLS Inspection | [catonetworks/bulk-tls-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-tls-rules/cato) |
| WAN Firewall | [catonetworks/bulk-wf-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-wf-rules/cato) |
| WAN Network | [catonetworks/bulk-wnw-rules/cato](https://registry.terraform.io/modules/catonetworks/bulk-wnw-rules/cato) |

## Importing existing deployments (brownfield)

The module is **create-only** — every resource issues an `add*`/`create*` mutation. Pointed at a
tenant that already contains same-named objects, a plain `apply` fails `DUPLICATE_NAME` /
`"<name> already exists"`. To adopt a tenant that already holds the config, use Terraform
`import` blocks so Terraform takes ownership instead of re-creating. A clean adoption plan reads
`N to import, 0 to add / change / destroy` (plus the always-created `cato_bulk_*_move_rule` /
guard resources, which have no live object and show as `to add`).

### Addressing

`import` blocks are root-only, so they live in your **root** module and every `to` address nests
under `module.tenant_config.*`. The counted submodules (the sites module and all 18 policy
families) carry an index `[0]`. The three address shapes:

```hcl
# native tier-0 / tier-1 resource (keyed by object name)
to = module.tenant_config.cato_mailing_list.this["<name>"]

# socket-site submodule resource (sites module is counted -> [0])
to = module.tenant_config.module.sites[0].module.socket-site["<site>"].cato_socket_site.site

# policy-family submodule resource (each family is counted -> [0])
to = module.tenant_config.module.if_rules[0].cato_if_rule.rules["<rule>"]
```

### Data-driven import (whole tenant)

Drive the import blocks from the same `config_data/*.json` you feed the module, keying each import
exactly as the module's `for_each` does and importing by the Cato id in the export. Native types
key by object `name`; static hosts by `"<site>:<host>"` (id `"<site_id>/<host_id>"`); vSocket
network ranges by `"<site>:<name> (<subnet>)"`; policy rules/sections by rule/section name.

```hcl
locals {
  mig_dir             = "${path.module}/config_data"
  custom_applications = try(jsondecode(file("${local.mig_dir}/custom_applications.json")), [])
}

# one-of-each native example
import {
  for_each = { for a in local.custom_applications : a.name => a }
  to       = module.tenant_config.cato_custom_application.this[each.key]
  id       = each.value.id
}

# one policy-family example (Internet Firewall rules)
locals {
  ifw = jsondecode(file("${local.mig_dir}/all_ifw_rules_and_sections.json")).data.policy.internetFirewall.policy
}
import {
  for_each = { for r in local.ifw.rules : r.rule.name => r.rule }
  to       = module.tenant_config.module.if_rules[0].cato_if_rule.rules[each.key]
  id       = each.value.id
}
```

### Canonical migration file (source of truth)

A complete, copy-ready set of import blocks for **every** type (tier 0 → sites → all 18 policy
families, including sub-policies, the webhook root/related split, and composite host/range keys)
ships as a single parked file **in this module's root**, and is the **one source of truth**:

```
migration.tf.parked   # at the root of the terraform-cato-tenant-config module
```

Every `to` address in it is already written for the wrapped structure
(`module.tenant_config.module.<fam>[0].…`), and its import ids are read from `${local.config_dir}`
— so it drops into any deployment root **unchanged**, as long as that root (a) calls the module as
`module "tenant_config"` and (b) defines `local.config_dir` pointing at that deployment's
`config_data` export (the `deployment-*` roots already do both). Copy the same file into each
deployment root; do not hand-maintain per-deployment variants — edit the canonical file and
re-copy.

<details>
<summary><strong>Show the migration.tf structure</strong> (abridged — the shipped file covers every type)</summary>

```hcl
# Import ids are read from the SAME config_data/*.json the module consumes, via the
# deployment root's local.config_dir. Empty-fallback so a missing file never breaks plan.
locals {
  custom_applications    = try(jsondecode(file("${local.config_dir}/custom_applications.json")), [])
  vsocket_sites_data     = try(jsondecode(file("${local.config_dir}/vsocket_sites.json")).sites, [])
  static_hosts           = [for h in try(jsondecode(file("${local.config_dir}/static_hosts.json")), []) : h /* ...filtered to managed sites... */]
  # ...one local per type (tier-0 lists, webhook root/related split, vsocket ranges, policy families)...
}

# Tier 0 — native account object, keyed by name, imported by Cato id
import {
  for_each = { for a in local.custom_applications : a.name => a }
  to       = module.tenant_config.cato_custom_application.this[each.key]
  id       = each.value.id
}

# Tier 1 — socket site inside the counted sites submodule (-> [0])
import {
  for_each = { for s in try(local._mig_ss.sites, []) : s.name => s }
  to       = module.tenant_config.module.sites[0].module.socket-site[each.key].cato_socket_site.site
  id       = each.value.id
}

# Tier 1 — static host, composite key "<site>:<host>", composite id "<site_id>/<host_id>"
import {
  for_each = { for h in local.static_hosts : "${h.site_name}:${h.name}" => h }
  to       = module.tenant_config.cato_static_host.this[each.key]
  id       = "${each.value.site_id}/${each.value.id}"
}

# Tier 2 — policy family (counted -> [0]); sections, rules, sub-policies, and sub-rules each get a block
import {
  for_each = { for r in local.ifw.rules : r.rule.name => r.rule }
  to       = module.tenant_config.module.if_rules[0].cato_if_rule.rules[each.key]
  id       = each.value.id
}
```
</details>

### One-shot workflow

```bash
# 1. copy the canonical file from the module into THIS deployment root
cp ../path/to/terraform-cato-tenant-config/migration.tf.parked ./migration.tf.parked

mv migration.tf.parked migration.tf   # 2. activate (the .parked suffix makes Terraform ignore it)
terraform plan                        # 3. expect: N to import, 0 to add/change/destroy
terraform apply                       # 4. adopt live objects into state
mv migration.tf migration.tf.parked   # 5. re-park (or delete) after a successful apply
```

**Gotchas.** Use the tenant's OWN export so the ids match. Keep `config_data` filenames
**canonical/unsuffixed** (`all_wf_rules_and_sections.json`, `socket_sites.json`, …) — the module
resolves fixed names with no glob, so an account-suffixed export (`..._<accountID>.json`) is
silently skipped by both the module and these import blocks. After adoption, a `change` in the
plan means an export is stale — re-export rather than letting Terraform overwrite the live tenant.

## Authors

Maintained by [Cato Networks](https://github.com/catonetworks).

## License

Apache 2 Licensed. See [LICENSE](./LICENSE) for full details.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7.0 |
| <a name="requirement_cato"></a> [cato](#requirement\_cato) | >= 2.0.1 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_cato"></a> [cato](#provider\_cato) | >= 2.0.1 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_amfh_rules"></a> [amfh\_rules](#module\_amfh\_rules) | catonetworks/bulk-amfh-rules/cato | 0.0.3 |
| <a name="module_ao_rules"></a> [ao\_rules](#module\_ao\_rules) | catonetworks/bulk-ao-rules/cato | 0.0.3 |
| <a name="module_apc_rules"></a> [apc\_rules](#module\_apc\_rules) | catonetworks/bulk-app-control-rules/cato | 0.0.5 |
| <a name="module_atr_rules"></a> [atr\_rules](#module\_atr\_rules) | catonetworks/bulk-atr-rules/cato | 0.0.3 |
| <a name="module_cc_rules"></a> [cc\_rules](#module\_cc\_rules) | catonetworks/bulk-cc-rules/cato | 0.0.3 |
| <a name="module_dia_rules"></a> [dia\_rules](#module\_dia\_rules) | catonetworks/bulk-dia-rules/cato | 0.0.3 |
| <a name="module_if_rules"></a> [if\_rules](#module\_if\_rules) | catonetworks/bulk-if-rules/cato | 0.0.13 |
| <a name="module_lan_fw_rules"></a> [lan\_fw\_rules](#module\_lan\_fw\_rules) | catonetworks/bulk-lan-fw-rules/cato | 0.0.3 |
| <a name="module_pa_rules"></a> [pa\_rules](#module\_pa\_rules) | catonetworks/bulk-private-access/cato | 0.0.3 |
| <a name="module_rpf_rules"></a> [rpf\_rules](#module\_rpf\_rules) | catonetworks/bulk-rpf-rules/cato | 0.0.6 |
| <a name="module_sb_rules"></a> [sb\_rules](#module\_sb\_rules) | catonetworks/bulk-sb-rules/cato | 0.0.3 |
| <a name="module_sites"></a> [sites](#module\_sites) | catonetworks/socket-bulk-sites/cato | 0.0.17 |
| <a name="module_ssia_rules"></a> [ssia\_rules](#module\_ssia\_rules) | catonetworks/bulk-ssia-rules/cato | 0.0.3 |
| <a name="module_st_rules"></a> [st\_rules](#module\_st\_rules) | catonetworks/bulk-st-rules/cato | 0.0.3 |
| <a name="module_swp_rules"></a> [swp\_rules](#module\_swp\_rules) | catonetworks/bulk-swp-rules/cato | 0.0.3 |
| <a name="module_tls_rules"></a> [tls\_rules](#module\_tls\_rules) | catonetworks/bulk-tls-rules/cato | 0.0.5 |
| <a name="module_ts_rules"></a> [ts\_rules](#module\_ts\_rules) | catonetworks/bulk-ts-rules/cato | 0.0.3 |
| <a name="module_wf_rules"></a> [wf\_rules](#module\_wf\_rules) | catonetworks/bulk-wf-rules/cato | 0.0.14 |
| <a name="module_wnw_rules"></a> [wnw\_rules](#module\_wnw\_rules) | catonetworks/bulk-wnw-rules/cato | 0.0.5 |

## Resources

| Name | Type |
| ---- | ---- |
| [cato_allocated_ip.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/allocated_ip) | resource |
| [cato_app_connector.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/app_connector) | resource |
| [cato_cloud_interconnect_site.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/cloud_interconnect_site) | resource |
| [cato_custom_application.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/custom_application) | resource |
| [cato_dhcp_relay_group.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/dhcp_relay_group) | resource |
| [cato_fqdn_container.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/fqdn_container) | resource |
| [cato_global_ip_ranges.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/global_ip_ranges) | resource |
| [cato_group.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/group) | resource |
| [cato_ip_address_range_container.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/ip_address_range_container) | resource |
| [cato_ipsec_site.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/ipsec_site) | resource |
| [cato_mailing_list.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/mailing_list) | resource |
| [cato_network_range.vsocket](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/network_range) | resource |
| [cato_private_access_section.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/private_access_section) | resource |
| [cato_private_app.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/private_app) | resource |
| [cato_socket_site.vsocket](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/socket_site) | resource |
| [cato_static_host.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/static_host) | resource |
| [cato_subscription_group.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/subscription_group) | resource |
| [cato_webhook.related](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/webhook) | resource |
| [cato_webhook.root](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/webhook) | resource |
| [cato_wifi_ssid.this](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/resources/wifi_ssid) | resource |
| [terraform_data.configs_ready](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [terraform_data.dependencies_ready](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [cato_allocatedIp.ipsec](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/data-sources/allocatedIp) | data source |
| [cato_allocatedIp.rpf](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/data-sources/allocatedIp) | data source |
| [cato_allocatedIp.wnw](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/data-sources/allocatedIp) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_config_dir"></a> [config\_dir](#input\_config\_dir) | Directory holding the exported config\_data/*.json files, using the default<br/>filenames `catocli export` writes (global\_ip\_ranges.json, socket\_sites.json,<br/>all\_ifw\_rules\_and\_sections.json, ...). Any file not present in the directory<br/>is simply skipped -- deploy one, several, or all config types. Set to null and<br/>use config\_files to point at individual files instead. | `string` | `null` | no |
| <a name="input_config_files"></a> [config\_files](#input\_config\_files) | Per-type overrides of the source file path, keyed by canonical config type.<br/>Three-state resolution per key:<br/>  - "<path>" : read that explicit file (overrides config\_dir).<br/>  - null     : SKIP this type, even if config\_dir holds its default file.<br/>  - absent   : fall back to config\_dir/<default filename>.<br/>Keys are the canonical type names, e.g.:<br/>  config\_files = {<br/>    socket\_sites = "/abs/path/socket\_sites.json"   # explicit file<br/>    wf\_rules     = null                            # disable WAN Firewall on this target<br/>  }<br/>Valid keys: global\_ip\_ranges, custom\_applications, fqdn\_containers,<br/>ip\_range\_containers, mailing\_lists, webhooks, subscription\_groups,<br/>dhcp\_relay\_groups, allocated\_ips, socket\_sites, vsocket\_sites, ipsec\_sites,<br/>static\_hosts, interconnect\_sites, app\_connectors, private\_applications,<br/>groups, ao\_rules, amfh\_rules, atr\_rules, apc\_rules, cc\_rules, dia\_rules,<br/>ifw\_rules, lan\_fw\_rules, pa\_rules, rpf\_rules, ssia\_rules, swp\_rules, sb\_rules,<br/>st\_rules, ts\_rules, tls\_rules, wf\_rules, wnw\_rules. | `map(string)` | `{}` | no |
| <a name="input_webhook_default_auth"></a> [webhook\_default\_auth](#input\_webhook\_default\_auth) | INTERIM placeholder auth for webhooks that have no webhook\_secrets entry.<br/>The cato\_webhook resource requires exactly one of basic/bearer/custom and has<br/>no NO\_AUTH input (NoAuth is an output-only type), so NO\_AUTH webhooks cannot<br/>be expressed today -- they (and any webhook lacking a real secret) are created<br/>with this placeholder custom header until the provider gains NO\_AUTH support.<br/>NOTE: this means a NO\_AUTH webhook will send this extra header on every call;<br/>override it or supply a real webhook\_secrets entry for production use. | <pre>object({<br/>    basic  = optional(object({ username = string, password = string }))<br/>    bearer = optional(object({ bearer_token = string }))<br/>    custom = optional(object({ name = string, value = string }))<br/>  })</pre> | <pre>{<br/>  "custom": {<br/>    "name": "X-Cato-Webhook-Placeholder",<br/>    "value": "placeholder"<br/>  }<br/>}</pre> | no |
| <a name="input_webhook_secrets"></a> [webhook\_secrets](#input\_webhook\_secrets) | Auth secrets for webhooks, keyed by webhook name (matching webhooks.json).<br/>The webhook export is credential-free, so the secret auth material is supplied<br/>here (set in a gitignored *.tfvars). NO\_AUTH webhooks need NO entry. Provide<br/>exactly one of basic / bearer / custom per entry, matching the webhook's authType:<br/>  webhook\_secrets = {<br/>    "My Basic Hook"  = { basic  = { username = "u", password = "p" } }<br/>    "My Bearer Hook" = { bearer = { bearer\_token = "t" } }<br/>    "My Custom Hook" = { custom = { name = "x-api-key", value = "secret" } }<br/>  }<br/>A non-NO\_AUTH webhook without an entry is created with webhook\_default\_auth. | <pre>map(object({<br/>    basic  = optional(object({ username = string, password = string }))<br/>    bearer = optional(object({ bearer_token = string }))<br/>    custom = optional(object({ name = string, value = string }))<br/>  }))</pre> | `{}` | no |
| <a name="input_wifi_ssid_passkeys"></a> [wifi\_ssid\_passkeys](#input\_wifi\_ssid\_passkeys) | Wi-Fi PSK passkeys keyed "<site name>:<ssid name>". Required for every PSK SSID in socket\_sites.json (Cato never exports passkeys). | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_allocated_ips"></a> [allocated\_ips](#output\_allocated\_ips) | Allocated IPs by source display name -> id. |
| <a name="output_always_on"></a> [always\_on](#output\_always\_on) | Always-On (bulk-ao-rules) submodule output; null when not deployed. |
| <a name="output_anti_malware_file_hash"></a> [anti\_malware\_file\_hash](#output\_anti\_malware\_file\_hash) | Anti-Malware File Hash (bulk-amfh-rules) submodule output; null when not deployed. |
| <a name="output_app_connectors"></a> [app\_connectors](#output\_app\_connectors) | App connectors by name -> id. |
| <a name="output_app_tenant_restriction"></a> [app\_tenant\_restriction](#output\_app\_tenant\_restriction) | App Tenant Restriction (bulk-atr-rules) submodule output; null when not deployed. |
| <a name="output_application_control"></a> [application\_control](#output\_application\_control) | Application Control (bulk-app-control-rules) submodule output; null when not deployed. |
| <a name="output_client_connectivity"></a> [client\_connectivity](#output\_client\_connectivity) | Client Connectivity (bulk-cc-rules) submodule output; null when not deployed. |
| <a name="output_config_paths"></a> [config\_paths](#output\_config\_paths) | Map of config type -> resolved source file path (null when the type is skipped or has no default folder). |
| <a name="output_config_present"></a> [config\_present](#output\_config\_present) | Map of config type -> bool: whether a readable source file was resolved (and therefore deployed) for each type. |
| <a name="output_custom_applications"></a> [custom\_applications](#output\_custom\_applications) | Custom applications by name -> id. |
| <a name="output_dhcp_relay_groups"></a> [dhcp\_relay\_groups](#output\_dhcp\_relay\_groups) | DHCP relay groups by name -> id. |
| <a name="output_dynamic_ip_allocation"></a> [dynamic\_ip\_allocation](#output\_dynamic\_ip\_allocation) | Dynamic IP Allocation (bulk-dia-rules) submodule output; null when not deployed. |
| <a name="output_fqdn_containers"></a> [fqdn\_containers](#output\_fqdn\_containers) | FQDN containers by name -> id. |
| <a name="output_global_ip_ranges"></a> [global\_ip\_ranges](#output\_global\_ip\_ranges) | The account's global IP ranges (name/ip\_range/description), empty when none deployed. |
| <a name="output_groups"></a> [groups](#output\_groups) | Groups by name -> id. |
| <a name="output_groups_skipped_unmanaged_members"></a> [groups\_skipped\_unmanaged\_members](#output\_groups\_skipped\_unmanaged\_members) | Group names omitted because a site-scoped member references a site/subnet/host not managed on this target. |
| <a name="output_interconnect_sites"></a> [interconnect\_sites](#output\_interconnect\_sites) | Cloud Interconnect placeholder sites by name -> site id. |
| <a name="output_internet_firewall"></a> [internet\_firewall](#output\_internet\_firewall) | Internet Firewall (bulk-if-rules) submodule output; null when not deployed. |
| <a name="output_ip_range_containers"></a> [ip\_range\_containers](#output\_ip\_range\_containers) | IP address range containers by name -> id. |
| <a name="output_ipsec_sites"></a> [ipsec\_sites](#output\_ipsec\_sites) | IPSec placeholder sites by name -> site id. |
| <a name="output_lan_firewall"></a> [lan\_firewall](#output\_lan\_firewall) | LAN Firewall (bulk-lan-fw-rules) submodule output; null when not deployed. |
| <a name="output_mailing_lists"></a> [mailing\_lists](#output\_mailing\_lists) | Mailing lists by name -> id. |
| <a name="output_private_access"></a> [private\_access](#output\_private\_access) | Private Access (bulk-private-access) submodule output; null when not deployed. |
| <a name="output_private_access_sections"></a> [private\_access\_sections](#output\_private\_access\_sections) | Private Access policy sections by section name -> id (root-managed; the other families manage sections inside their submodule). |
| <a name="output_private_apps"></a> [private\_apps](#output\_private\_apps) | Private applications by name -> id. |
| <a name="output_remote_port_forward"></a> [remote\_port\_forward](#output\_remote\_port\_forward) | Remote Port Forward (bulk-rpf-rules) submodule output; null when not deployed. |
| <a name="output_sdp_static_ip_allocation"></a> [sdp\_static\_ip\_allocation](#output\_sdp\_static\_ip\_allocation) | SDP Static IP Allocation (bulk-ssia-rules) submodule output; null when not deployed. |
| <a name="output_site_web_proxy"></a> [site\_web\_proxy](#output\_site\_web\_proxy) | Site Web Proxy (bulk-swp-rules) submodule output; null when not deployed. |
| <a name="output_socket_bypass"></a> [socket\_bypass](#output\_socket\_bypass) | Socket Bypass (bulk-sb-rules) submodule output; null when not deployed. |
| <a name="output_socket_site_ids"></a> [socket\_site\_ids](#output\_socket\_site\_ids) | Socket (physical) sites by name -> id, lifted from the socket-bulk-sites submodule. |
| <a name="output_socket_sites"></a> [socket\_sites](#output\_socket\_sites) | Full output object of the socket-bulk-sites submodule (null when no socket\_sites config). Includes per-site ids, interfaces, and ranges. |
| <a name="output_split_tunnel"></a> [split\_tunnel](#output\_split\_tunnel) | Split Tunnel (bulk-st-rules) submodule output; null when not deployed. |
| <a name="output_static_host_ids"></a> [static\_host\_ids](#output\_static\_host\_ids) | Static hosts by "<site name>:<host name>" -> id. |
| <a name="output_static_hosts_skipped_unmanaged_site"></a> [static\_hosts\_skipped\_unmanaged\_site](#output\_static\_hosts\_skipped\_unmanaged\_site) | Hosts omitted because their site\_name is not a managed socket/vSocket site. |
| <a name="output_subscription_groups"></a> [subscription\_groups](#output\_subscription\_groups) | Subscription groups by name -> id. |
| <a name="output_terminal_server"></a> [terminal\_server](#output\_terminal\_server) | Terminal Server (bulk-ts-rules) submodule output; null when not deployed. |
| <a name="output_tls_inspection"></a> [tls\_inspection](#output\_tls\_inspection) | TLS Inspection (bulk-tls-rules) submodule output; null when not deployed. |
| <a name="output_vsocket_network_ranges"></a> [vsocket\_network\_ranges](#output\_vsocket\_network\_ranges) | Network ranges inside vSocket placeholder sites, "<site>:<range> (<subnet>)" -> id. |
| <a name="output_vsocket_sites"></a> [vsocket\_sites](#output\_vsocket\_sites) | Cloud/vSocket placeholder sites by name -> site id. |
| <a name="output_wan_firewall"></a> [wan\_firewall](#output\_wan\_firewall) | WAN Firewall (bulk-wf-rules) submodule output; null when not deployed. |
| <a name="output_wan_network"></a> [wan\_network](#output\_wan\_network) | WAN Network (bulk-wnw-rules) submodule output; null when not deployed. |
| <a name="output_webhooks"></a> [webhooks](#output\_webhooks) | Webhooks (root + related) by name -> id. |
| <a name="output_wifi_ssids"></a> [wifi\_ssids](#output\_wifi\_ssids) | Wi-Fi SSIDs by "<site>:<ssid>" -> id. |
<!-- END_TF_DOCS -->
