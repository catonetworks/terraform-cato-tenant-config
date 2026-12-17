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
      version = ">= 2.1.0"
    }
  }
}

variable "cato_profile" { default = null }
variable "config_files" {
  type    = map(string)
  default = {}
}

provider "cato" {
  profile = var.cato_profile
}

locals {
  config_dir = "${path.module}/config_data"
}

module "tenant_config" {
  source  = "catonetworks/tenant-config/cato"
  version = ">= 0.1.2"

  # Read every default-named JSON present in this folder.
  config_dir = local.config_dir

  # Optional per-type overrides: explicit path, or null to skip a type.
  # var.config_files is merged last so it can still override any of these.
  config_files = merge({
    # wf_rules     = null                               # don't manage WAN Firewall here
    # socket_sites = "${local.config_dir}/other_sites.json"  # read socket sites from elsewhere
  }, var.config_files)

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
`config_files` keys, what each manages, and the file it reads are listed per tier below.

### Tier 0 — account dependencies

File per key: `<key>.json` (e.g. `global_ip_ranges.json`).

| Key | Manages |
| --- | --- |
| `global_ip_ranges` | Global IP ranges |
| `custom_applications` | Custom applications |
| `fqdn_containers` | FQDN containers |
| `ip_range_containers` | IP address range containers |
| `mailing_lists` | Mailing lists |
| `webhooks` | Webhooks (notification integrations) |
| `subscription_groups` | Subscription groups |
| `dhcp_relay_groups` | DHCP relay groups |
| `allocated_ips` | PoP-allocated IP addresses |

### Tier 1 — sites & configs

File per key: `<key>.json` (e.g. `socket_sites.json`).

| Key | Manages |
| --- | --- |
| `socket_sites` | Physical/virtual socket sites (+ interfaces, ranges, LAG, Wi-Fi SSIDs) |
| `vsocket_sites` | vSocket sites (AWS / Azure / GCP / ESX) |
| `ipsec_sites` | IPSec IKEv2 sites |
| `static_hosts` | Static hosts (per site) |
| `interconnect_sites` | Cloud Interconnect sites |
| `app_connectors` | ZTNA app connectors (and their connector groups) |
| `private_applications` | Private applications (ZTNA) |
| `groups` | Groups |

### Tier 2 — policy families

File per key: `all_<key>_and_sections.json` (e.g. `all_ifw_rules_and_sections.json`).

| Key | Manages |
| --- | --- |
| `ao_rules` | ZTNA Always-On rules |
| `amfh_rules` | Anti-Malware File Hash rules |
| `atr_rules` | App Tenant Restriction rules |
| `apc_rules` | Application Control rules |
| `cc_rules` | Client Connectivity rules |
| `dia_rules` | Dynamic IP Allocation rules |
| `ifw_rules` | Internet Firewall rules |
| `lan_fw_rules` | LAN Firewall (socketLan) rules |
| `pa_rules` | Private Access rules |
| `rpf_rules` | Remote Port Forwarding rules |
| `ssia_rules` | SDP Static IP Allocation rules |
| `swp_rules` | Site Web Proxy rules |
| `sb_rules` | Socket Bypass rules |
| `st_rules` | Split Tunnel rules |
| `ts_rules` | Terminal Server rules |
| `tls_rules` | TLS Inspection rules |
| `wf_rules` | WAN Firewall rules |
| `wnw_rules` | WAN Network rules |

## Two ways to supply config

**(a) Single folder — `config_dir`.** Point at one folder holding the
default-named exports and the module reads whichever of them are present:

```hcl
locals {
  config_dir = "${path.module}/config_data"
}

module "tenant_config" {
  source  = "catonetworks/tenant-config/cato"
  version = ">= 0.1.2"

  config_dir = local.config_dir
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
locals {
  config_dir = "${path.module}/config_data"
}

module "tenant_config" {
  source  = "catonetworks/tenant-config/cato"
  version = ">= 0.1.2"

  # Fallback for any type not explicitly listed below.
  config_dir = local.config_dir

  # var.config_files is merged last so it can still override any of these.
  config_files = merge({
    # ---- Tier 0: account dependencies ----
    global_ip_ranges    = "${local.config_dir}/global_ip_ranges.json" # Global IP ranges
    custom_applications = "${local.config_dir}/custom_applications.json" # Custom applications
    fqdn_containers     = "${local.config_dir}/fqdn_containers.json" # FQDN containers
    ip_range_containers = "${local.config_dir}/ip_range_containers.json" # IP address range containers
    mailing_lists       = "${local.config_dir}/mailing_lists.json" # Mailing lists
    webhooks            = "${local.config_dir}/webhooks.json" # Webhooks (notification integrations)
    subscription_groups = "${local.config_dir}/subscription_groups.json" # Subscription groups
    dhcp_relay_groups   = "${local.config_dir}/dhcp_relay_groups.json" # DHCP relay groups
    allocated_ips       = "${local.config_dir}/allocated_ips.json" # PoP-allocated IP addresses

    # ---- Tier 1: sites & configs ----
    socket_sites         = "${local.config_dir}/socket_sites.json" # Physical/virtual socket sites (+ interfaces, ranges, LAG, Wi-Fi SSIDs)
    vsocket_sites        = "${local.config_dir}/vsocket_sites.json" # vSocket sites (AWS / Azure / GCP / ESX)
    ipsec_sites          = "${local.config_dir}/ipsec_sites.json" # IPSec IKEv2 sites
    static_hosts         = "${local.config_dir}/static_hosts.json" # Static hosts (per site)
    interconnect_sites   = "${local.config_dir}/interconnect_sites.json" # Cloud Interconnect sites
    app_connectors       = "${local.config_dir}/app_connectors.json" # ZTNA app connectors (and their connector groups)
    private_applications = "${local.config_dir}/private_applications.json" # Private applications (ZTNA)
    groups               = "${local.config_dir}/groups.json" # Advanced Groups

    # ---- Tier 2: policy families ----
    ao_rules     = "${local.config_dir}/all_ao_rules_and_sections.json" # ZTNA Always-On rules
    amfh_rules   = "${local.config_dir}/all_amfh_rules_and_sections.json" # Anti-Malware File Hash rules
    atr_rules    = "${local.config_dir}/all_atr_rules_and_sections.json" # App Tenant Restriction rules
    apc_rules    = "${local.config_dir}/all_apc_rules_and_sections.json" # Application Control rules
    cc_rules     = "${local.config_dir}/all_cc_rules_and_sections.json" # Client Connectivity rules
    dia_rules    = "${local.config_dir}/all_dia_rules_and_sections.json" # Dynamic IP Allocation rules
    ifw_rules    = "${local.config_dir}/all_ifw_rules_and_sections.json" # Internet Firewall rules
    lan_fw_rules = "${local.config_dir}/all_lan_fw_rules_and_sections.json" # LAN Firewall (socketLan) rules
    pa_rules     = "${local.config_dir}/all_pa_rules_and_sections.json" # Private Access rules
    rpf_rules    = "${local.config_dir}/all_rpf_rules_and_sections.json" # Remote Port Forwarding rules
    ssia_rules   = "${local.config_dir}/all_ssia_rules_and_sections.json" # SDP Static IP Allocation rules
    swp_rules    = "${local.config_dir}/all_swp_rules_and_sections.json" # Site Web Proxy rules
    sb_rules     = "${local.config_dir}/all_sb_rules_and_sections.json" # Socket Bypass rules
    st_rules     = "${local.config_dir}/all_st_rules_and_sections.json" # Split Tunnel rules
    ts_rules     = "${local.config_dir}/all_ts_rules_and_sections.json" # Terminal Server rules
    tls_rules    = "${local.config_dir}/all_tls_rules_and_sections.json" # TLS Inspection rules
    wf_rules     = null # WAN Firewall rules (null here = example how to skip a family on this target)
    wnw_rules    = "${local.config_dir}/all_wnw_rules_and_sections.json" # WAN Network rules
  }, var.config_files)

  # Brownfield - Add specific rule types to import using ids in the source config data
  import_from_ids = {
    ao_rules     = true
    amfh_rules   = true
    atr_rules    = true
    apc_rules    = true
    cc_rules     = true
    dia_rules    = true
    ifw_rules    = true
    lan_fw_rules = true
    pa_rules     = true
    rpf_rules    = true
    ssia_rules   = true
    swp_rules    = true
    sb_rules     = true
    st_rules     = true
    ts_rules     = true
    tls_rules    = true
    wf_rules     = true
    wnw_rules    = true
  }
}
```

### Deploy one policy at a time (empty-fallback auto-skip)

Policy families have one extra rule on top of the three-state resolution above:
a family reached via the **`config_dir` fallback** (its key absent from
`config_files`) that decodes to **0 rules** is treated as absent — its bulk
submodule is `count = 0` and it is skipped, instead of tripping that module's
empty-policy guard. This lets a deployment name **only** the policy families it
wants in `config_files` and let every other family fall back; any that happen to
be empty in the export just skip, with no per-target `= null` bookkeeping:

```hcl
config_files = {
  ifw_rules = "${local.config_dir}/all_ifw_rules_and_sections.json"
  # all other families fall back to config_dir; empty ones auto-skip.
}
```

A family named **explicitly** in `config_files` is always managed even when
empty, so its empty-policy guard still fires on a truncated / wrong-tenant export
(use the module's `allow_empty_policy` to override for a genuine greenfield /
teardown). Set a family to `null` only to force-skip one that *does* have rules.
Non-policy (Tier 0 / Tier 1) types are unaffected: present iff the file exists.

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

Adoption is **module-driven**: flip a toggle and the module imports itself from the ids already in
your export — there are no hand-written `import` blocks to maintain. `import_all_from_ids = true`
adopts the **whole tenant** (Tier 0/1 + sites + all 18 policy families); the per-family
`import_from_ids` map adopts only the families you choose. See the two examples below.

### Module-driven import — `import_all_from_ids` / `import_from_ids`

The module carries embedded `import` blocks (Terraform >= 1.16), so adoption is a toggle rather
than hand-written root blocks. It reads each object's Cato id from the **same export JSON it
already consumes** and imports by that id. The synthetic `cato_bulk_*_move_rule`, `terraform_data`
guards, policy singletons, and placeholder `"Default Section"` resources have no live id and are
always created.

**Example 1 — whole-tenant adoption** (one switch). Point `config_dir` at the tenant's own export
and set `import_all_from_ids = true`; every Tier 0/1 object, site, and policy family is adopted:

```hcl
module "tenant_config" {
  source  = "catonetworks/tenant-config/cato"
  version = ">= 0.1.2"

  config_dir = local.config_dir

  webhook_secrets    = var.webhook_secrets
  wifi_ssid_passkeys = var.wifi_ssid_passkeys

  allow_empty_sites  = var.allow_empty_sites
  allow_empty_policy = var.allow_empty_policy

  # Adopt the ENTIRE tenant from the export's ids instead of creating:
  import_all_from_ids = true
}
```

**Example 2 — selective** (per family). List only the families you want in `config_files`, then
adopt each with the per-family `import_from_ids` map (keys identical to the `config_files` keys).
Families set to `false`/absent are created; `import_all_from_ids` stays `false` (default):

```hcl
module "tenant_config" {
  source  = "catonetworks/tenant-config/cato"
  version = ">= 0.1.2"

  config_files = merge({
    ifw_rules = "${local.config_dir}/all_ifw_rules_and_sections.json"
    wf_rules  = "${local.config_dir}/all_wf_rules_and_sections.json"
  }, var.config_files)

  webhook_secrets    = var.webhook_secrets
  wifi_ssid_passkeys = var.wifi_ssid_passkeys

  allow_empty_sites  = var.allow_empty_sites
  allow_empty_policy = var.allow_empty_policy

  # Adopt just these families by id; everything else creates.
  import_from_ids = {
    ifw_rules = true
    wf_rules  = true
  }
}
```

Scope and precedence:

- **`import_all_from_ids = true`** adopts the whole tenant — every Tier 0 dependency, every
  Tier 1 site (incl. the socket-site submodule tree: interfaces, ranges, LAG members, SSIDs),
  the native Private Access sections, and all 18 policy families. The per-family
  `import_from_ids` map is **not** consulted.
- **`import_all_from_ids = false`** (default) — each policy family reads `import_from_ids[<key>]`
  (absent/false = create), so you can mix created and adopted families in one apply. Valid keys are
  the **18 policy-family (`*_rules`) keys only** — `ao_rules`, `amfh_rules`, `atr_rules`, `apc_rules`,
  `cc_rules`, `dia_rules`, `ifw_rules`, `lan_fw_rules`, `pa_rules`, `rpf_rules`, `ssia_rules`,
  `swp_rules`, `sb_rules`, `st_rules`, `ts_rules`, `tls_rules`, `wf_rules`, `wnw_rules`. Tier 0/1 keys
  (sites, groups, app connectors, …) are **not** accepted here; Tier 0/1 objects are created in this
  mode — set `import_all_from_ids = true` to adopt them too.

A clean whole-tenant adoption of an export taken from the same tenant reads
`N to import, 0 destroy`, with every real object imported and only the synthetic resources
showing as `to add`. A handful of `to change` (in-place) is normal — it means an exported value
drifted from live; re-export rather than letting Terraform overwrite the tenant.

## Targeting individual modules & resources (import / apply / destroy)

<details>
<summary><strong>Show targeting reference</strong> (addresses + apply / destroy / import examples for every module and sub-resource)</summary>

Everything the module manages is addressable with `-target` (and `terraform import`). Use this
to apply, re-apply, adopt, or remove **one family or one object** without touching the rest —
handy for demos, incremental rollout, and surgical fixes.

Every address is rooted at the name you give the module call. These examples assume
`module "tenant_config"` in your root; substitute your own module name. The 18 policy families
and the sites module are **counted** submodules, so their address always carries `[0]`.

**Quoting:** addresses that contain a `for_each` key — `["<name>"]` — must be single-quoted so
the shell doesn't eat the brackets/quotes:

```bash
terraform apply   -target='module.tenant_config.module.wf_rules[0].cato_wf_rule.rules["Wan FW Rule 1"]'
terraform destroy -target='module.tenant_config.module.wf_rules[0].cato_wf_rule.rules["Wan FW Rule 1"]'
terraform import  'module.tenant_config.module.wf_rules[0].cato_wf_rule.rules["Wan FW Rule 1"]' '<rule-id>'
```

> [!NOTE]
> `-target` is for exceptional, surgical operations. For routine brownfield adoption of a whole
> tenant, prefer the data-driven `import` blocks (see above) — they are root-only and cover every
> type at once. For a full teardown/rebuild of a demo tenant, prefer a plain `terraform destroy`
> then `terraform apply` (both are correctly ordered end-to-end by the module's dependency gates).
> A **partial shrink** — keeping/updating some policy rules while deleting the sites / global-IP-ranges
> / allocated-IPs they reference by name — cannot be ordered automatically (the references are
> server-side-by-name, so there is no dependency edge, and the create-order gates can't release a
> reference before deleting its object in the same apply). Do such changes as destroy-then-apply.

### `-target` here is **not** fully isolated — it reconciles the whole config layer

`terraform -target=X` applies **X plus its entire transitive dependency closure**. In this module,
every policy family is wired through the ordering gates:

```
module.<family>_rules[0]  →  terraform_data.configs_ready  →  (ALL tier-1: every socket/vSocket/IPSec
                                                               site, network range, host, app-connector,
                                                               private app, group …)
                                                            →  terraform_data.dependencies_ready
                                                               →  (ALL tier-0 dependencies)
```

So `‑target module.tenant_config.module.rpf_rules[0]` does **not** touch only RPF — it pulls in and
**reconciles the entire tier-0 + tier-1 config layer** beneath it. If anything in that closure has a
pending change, the targeted apply carries it out. In particular, **objects you removed from
`config_data` are pending *destroys*, and they sit in that closure — so a targeted apply of one
policy family will destroy them.**

**Why the gates exist.** Cato policy rules reference sites / IP ranges / groups / allocated-IPs **by
name** (resolved server-side), so Terraform has no natural dependency edges between a rule and the
objects it uses. The gates substitute a coarse "all deps → all configs → all policies" ordering for
those missing edges — which is what makes a correct whole-tenant build/teardown possible in one
apply. The cost of that one coherent ordered graph is that `-target` cannot isolate a single family.

**The nuance that matters.** On a tenant that is **already fully applied and in steady state**,
`-target module.<family>_rules[0]` shows **0 destroys** — the upstream closure is all no-op and you
apply just that family's new/edited rules. Targeting is only "dragging everything" when there are
**other pending changes (especially destroys) elsewhere in the closure** — e.g. mid-trim or
mid-teardown. `-target` does not *shield* you from those; it just scopes the operation to the
target's closure, pending changes included.

**When you need true per-family isolation**, don't use this aggregator — consume the standalone
`catonetworks/bulk-*` modules directly, each in its own root module / state. With no shared gate,
each family has an independent lifecycle you can apply or destroy without reconciling the rest. Use
*this* module when you want the whole tenant managed as one correctly-ordered unit; use the
individual bulk modules when you want independently targetable pieces.

| You want… | Use |
| --- | --- |
| Whole tenant as one unit, correct ordering, one apply | **this module** |
| Apply one family's edits on an otherwise-stable tenant | **this module + `-target`** (closure is no-op) |
| Independent per-family lifecycle (apply/destroy in isolation) | **standalone `catonetworks/bulk-*` modules**, separate state |

### Granularity

```bash
# A WHOLE policy family (submodule) — all its rules/sections/sub-policies + the move resource
terraform apply   -target='module.tenant_config.module.if_rules[0]'
terraform destroy -target='module.tenant_config.module.if_rules[0]'

# A WHOLE native type (all instances) — e.g. every static host, every group
terraform apply   -target='module.tenant_config.cato_static_host.this'
terraform apply   -target='module.tenant_config.cato_group.this'

# A SINGLE instance (by its for_each key)
terraform apply   -target='module.tenant_config.cato_group.this["Corporate SItes"]'
terraform import  'module.tenant_config.cato_custom_application.this["My App"]' '<app-id>'
```

### Tier 0 — dependencies (native, directly under the module; keyed by object name)

| Object | Address (`module.tenant_config.` + …) | Key / note |
| --- | --- | --- |
| Global IP ranges | `cato_global_ip_ranges.this[0]` | singleton — index `[0]`, not a name key |
| Custom applications | `cato_custom_application.this["<name>"]` | |
| FQDN containers | `cato_fqdn_container.this["<name>"]` | |
| IP range containers | `cato_ip_address_range_container.this["<name>"]` | |
| Mailing lists | `cato_mailing_list.this["<name>"]` | |
| Webhooks (root) | `cato_webhook.root["<name>"]` | webhooks are split root/related |
| Webhooks (related) | `cato_webhook.related["<name>"]` | reference another webhook |
| Subscription groups | `cato_subscription_group.this["<name>"]` | |
| DHCP relay groups | `cato_dhcp_relay_group.this["<name>"]` | |
| Allocated IPs | `cato_allocated_ip.this["<source display name>"]` | |

### Tier 1 — configs (native + the sites submodule)

| Object | Address (`module.tenant_config.` + …) | Key / note |
| --- | --- | --- |
| Socket sites (bulk submodule) | `module.sites[0]` | whole socket-bulk-sites module |
| …a single socket site | `module.sites[0].module.socket-site["<site>"].cato_socket_site.site` | nested submodule |
| vSocket sites | `cato_socket_site.vsocket["<name>"]` | |
| vSocket network ranges | `cato_network_range.vsocket["<site>:<range> (<subnet>)"]` | composite key |
| IPSec sites | `cato_ipsec_site.this["<name>"]` | |
| Static hosts | `cato_static_host.this["<site>:<host>"]` | composite key; import id `"<site_id>/<host_id>"` |
| Cloud Interconnect sites | `cato_cloud_interconnect_site.this["<name>"]` | |
| App connectors | `cato_app_connector.this["<name>"]` | |
| Private apps | `cato_private_app.this["<name>"]` | |
| Groups | `cato_group.this["<name>"]` | |
| Private Access sections | `cato_private_access_section.this["<section name>"]` | PA sections live at the root, not in the pa submodule |

### Tier 2 — policy families (each a counted submodule → `module.<family>_rules[0]`)

Prefix every address below with `module.tenant_config.`. Rules are keyed by rule name; sections by
section name; sub-rules by `"<sub-policy>::<rule>"`. The `cato_bulk_*_move_rule` and `cato_*_policy`
resources are singletons within each family (no key).

| Family | Submodule | Rules | Sections | Other (move / sub-policy / sub-rules) |
| --- | --- | --- | --- | --- |
| Always-On | `module.ao_rules[0]` | `cato_always_on_rule.rules["<rule>"]` | `cato_always_on_section.sections["<sec>"]` | `cato_always_on_rule_bulk.all_ao_rules` · `cato_always_on_policy.policy` |
| Anti-Malware File Hash | `module.amfh_rules[0]` | `cato_anti_malware_file_hash_rule.rules["<rule>"]` | `cato_anti_malware_file_hash_section.sections["<sec>"]` | `cato_bulk_anti_malware_file_hash_move_rule.all_amfh_rules` |
| App Tenant Restriction | `module.atr_rules[0]` | `cato_app_tenant_restriction_rule.rules["<rule>"]` | `cato_app_tenant_restriction_section.sections["<sec>"]` | `cato_bulk_app_tenant_restriction_move_rule.all_atr_rules` |
| Application Control | `module.apc_rules[0]` | `cato_application_control_rule.rules["<rule>"]` | `cato_application_control_section.sections["<sec>"]` | `cato_bulk_app_control_move_rule.all_apc_rules` |
| Client Connectivity | `module.cc_rules[0]` | `cato_client_connectivity_rule.rules["<rule>"]` | `cato_client_connectivity_section.sections["<sec>"]` | `cato_bulk_client_connectivity_move_rule.all_cc_rules` |
| Dynamic IP Allocation | `module.dia_rules[0]` | `cato_dynamic_ip_allocation_rule.rules["<rule>"]` | `cato_dynamic_ip_allocation_section.sections["<sec>"]` | `cato_bulk_dynamic_ip_allocation_move_rule.all_dia_rules` |
| Internet Firewall | `module.if_rules[0]` | `cato_if_rule.rules["<rule>"]` | `cato_if_section.sections["<sec>"]` | `cato_if_rule.sub_rules["<sub-policy>::<rule>"]` · `cato_if_sub_policy.sub_policies["<sub-policy>"]` · `cato_bulk_if_move_rule.all_if_rules` |
| LAN Firewall | `module.lan_fw_rules[0]` | `cato_socket_lan_firewall_rule.firewall_rules["<rule>"]` · `cato_socket_lan_network_rule.network_rules["<rule>"]` | `cato_socket_lan_section.sections["<sec>"]` · `cato_socket_lan_section.sub_sections["<sec>"]` | `cato_lf_sub_policy.sub_policies["<sub-policy>"]` · `cato_bulk_lf_move_rule.all_lan_fw_rules` |
| Private Access | `module.pa_rules[0]` | `cato_private_access_rule.rules["<rule>"]` | *(sections at root: `cato_private_access_section.this`)* | `cato_private_access_rule_bulk.all_pa_rules` · `cato_private_access_policy.policy` |
| Remote Port Forward | `module.rpf_rules[0]` | `cato_remote_port_forward_rule.rules["<rule>"]` | `cato_remote_port_forward_section.sections["<sec>"]` | `cato_bulk_remote_port_forward_move_rule.all_rpf_rules` |
| SDP Static IP Allocation | `module.ssia_rules[0]` | `cato_sdp_static_ip_allocation_rule.rules["<rule>"]` | `cato_sdp_static_ip_allocation_section.sections["<sec>"]` | `cato_bulk_sdp_static_ip_allocation_move_rule.all_ssia_rules` |
| Site Web Proxy | `module.swp_rules[0]` | `cato_site_web_proxy_rule.rules["<rule>"]` | `cato_site_web_proxy_section.sections["<sec>"]` | `cato_bulk_site_web_proxy_move_rule.all_swp_rules` |
| Socket Bypass | `module.sb_rules[0]` | `cato_socket_bypass_rule.rules["<rule>"]` | `cato_socket_bypass_section.sections["<sec>"]` | `cato_bulk_socket_bypass_move_rule.all_sb_rules` |
| Split Tunnel | `module.st_rules[0]` | `cato_split_tunnel_rule.rules["<rule>"]` | `cato_split_tunnel_section.sections["<sec>"]` | `cato_bulk_split_tunnel_move_rule.all_st_rules` |
| Terminal Server | `module.ts_rules[0]` | `cato_terminal_server_rule.rules["<rule>"]` | `cato_terminal_server_section.sections["<sec>"]` | `cato_bulk_terminal_server_move_rule.all_ts_rules` |
| TLS Inspection | `module.tls_rules[0]` | `cato_tls_rule.rules["<rule>"]` | `cato_tls_section.sections["<sec>"]` | `cato_bulk_tls_move_rule.all_if_rules` *(resource label is `all_if_rules` by history)* |
| WAN Firewall | `module.wf_rules[0]` | `cato_wf_rule.rules["<rule>"]` | `cato_wf_section.sections["<sec>"]` | `cato_wf_rule.sub_rules["<sub-policy>::<rule>"]` · `cato_wf_sub_policy.sub_policies["<sub-policy>"]` · `cato_bulk_wf_move_rule.all_wf_rules` |
| WAN Network | `module.wnw_rules[0]` | `cato_wnw_rule.rules["<rule>"]` | `cato_wnw_section.sections["<sec>"]` | `cato_bulk_wnw_move_rule.all_wnw_rules` |

### Worked examples

```bash
# Apply just the Internet Firewall family (rules + sections + move), nothing else
terraform apply -target='module.tenant_config.module.if_rules[0]'

# Re-apply a single WAN Firewall rule after editing its export
terraform apply -target='module.tenant_config.module.wf_rules[0].cato_wf_rule.rules["Wan FW Rule 1"]'

# Remove one Application Control rule from the tenant (leave the rest)
terraform destroy -target='module.tenant_config.module.apc_rules[0].cato_application_control_rule.rules["Block MS Teams Video Calls"]'

# Adopt one existing group into state by its Cato id
terraform import 'module.tenant_config.cato_group.this["Cloud Sites"]' '<group-id>'

# Adopt one existing IFW section by id
terraform import 'module.tenant_config.module.if_rules[0].cato_if_section.sections["Section 1"]' '<section-id>'

# Adopt a socket site (nested sites submodule)
terraform import 'module.tenant_config.module.sites[0].module.socket-site["NA-US-SAN-BR"].cato_socket_site.site' '<site-id>'
```

</details>

## Authors

Maintained by [Cato Networks](https://github.com/catonetworks).

## License

Apache 2 Licensed. See [LICENSE](./LICENSE) for full details.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.16.0 |
| <a name="requirement_cato"></a> [cato](#requirement\_cato) | >= 2.1.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_cato"></a> [cato](#provider\_cato) | >= 2.1.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_amfh_rules"></a> [amfh\_rules](#module\_amfh\_rules) | catonetworks/bulk-amfh-rules/cato | 0.2.0 |
| <a name="module_ao_rules"></a> [ao\_rules](#module\_ao\_rules) | catonetworks/bulk-ao-rules/cato | 0.1.0 |
| <a name="module_apc_rules"></a> [apc\_rules](#module\_apc\_rules) | catonetworks/bulk-app-control-rules/cato | 0.2.0 |
| <a name="module_atr_rules"></a> [atr\_rules](#module\_atr\_rules) | catonetworks/bulk-atr-rules/cato | 0.2.0 |
| <a name="module_cc_rules"></a> [cc\_rules](#module\_cc\_rules) | catonetworks/bulk-cc-rules/cato | 0.2.0 |
| <a name="module_dia_rules"></a> [dia\_rules](#module\_dia\_rules) | catonetworks/bulk-dia-rules/cato | 0.2.0 |
| <a name="module_if_rules"></a> [if\_rules](#module\_if\_rules) | catonetworks/bulk-if-rules/cato | 0.2.0 |
| <a name="module_lan_fw_rules"></a> [lan\_fw\_rules](#module\_lan\_fw\_rules) | catonetworks/bulk-lan-fw-rules/cato | 0.2.0 |
| <a name="module_pa_rules"></a> [pa\_rules](#module\_pa\_rules) | catonetworks/bulk-private-access/cato | 0.1.0 |
| <a name="module_rpf_rules"></a> [rpf\_rules](#module\_rpf\_rules) | catonetworks/bulk-rpf-rules/cato | 0.2.0 |
| <a name="module_sb_rules"></a> [sb\_rules](#module\_sb\_rules) | catonetworks/bulk-sb-rules/cato | 0.1.0 |
| <a name="module_sites"></a> [sites](#module\_sites) | catonetworks/socket-bulk-sites/cato | 0.0.19 |
| <a name="module_ssia_rules"></a> [ssia\_rules](#module\_ssia\_rules) | catonetworks/bulk-ssia-rules/cato | 0.1.0 |
| <a name="module_st_rules"></a> [st\_rules](#module\_st\_rules) | catonetworks/bulk-st-rules/cato | 0.1.0 |
| <a name="module_swp_rules"></a> [swp\_rules](#module\_swp\_rules) | catonetworks/bulk-swp-rules/cato | 0.1.0 |
| <a name="module_tls_rules"></a> [tls\_rules](#module\_tls\_rules) | catonetworks/bulk-tls-rules/cato | 0.2.0 |
| <a name="module_ts_rules"></a> [ts\_rules](#module\_ts\_rules) | catonetworks/bulk-ts-rules/cato | 0.1.0 |
| <a name="module_wf_rules"></a> [wf\_rules](#module\_wf\_rules) | catonetworks/bulk-wf-rules/cato | 0.2.0 |
| <a name="module_wnw_rules"></a> [wnw\_rules](#module\_wnw\_rules) | catonetworks/bulk-wnw-rules/cato | 0.2.0 |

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
| [terraform_data.configs_ready](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [terraform_data.dependencies_ready](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [cato_allocatedIp.ipsec](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/data-sources/allocatedIp) | data source |
| [cato_allocatedIp.rpf](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/data-sources/allocatedIp) | data source |
| [cato_allocatedIp.wnw](https://registry.terraform.io/providers/catonetworks/cato/latest/docs/data-sources/allocatedIp) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_allow_empty_policy"></a> [allow\_empty\_policy](#input\_allow\_empty\_policy) | Allow each bulk policy-family submodule to proceed when its rules list is empty<br/>(greenfield/teardown, or a config\_data subset that omits a family). Default true. Set false<br/>to re-arm each family's guard, which aborts on 0 rules so a truncated or wrong-tenant export<br/>cannot wipe a live policy. NOTE: the Internet Firewall bulk module (bulk-if-rules 0.0.13) does<br/>not expose this toggle, so ifw is always governed by that module's own default. | `bool` | `true` | no |
| <a name="input_allow_empty_sites"></a> [allow\_empty\_sites](#input\_allow\_empty\_sites) | Allow the socket-sites submodule to proceed when socket\_sites.json resolves to 0 sites<br/>(e.g. a vSocket-only tenant, or a greenfield/teardown run). Default true. Set false to<br/>re-arm the submodule's guard, which aborts on 0 sites so a truncated or wrong-tenant export<br/>cannot silently destroy every live socket site. | `bool` | `true` | no |
| <a name="input_amfh_rule_section_id_to_start_after"></a> [amfh\_rule\_section\_id\_to\_start\_after](#input\_amfh\_rule\_section\_id\_to\_start\_after) | Anti-Malware File Hash: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_ao_rule_section_id_to_start_after"></a> [ao\_rule\_section\_id\_to\_start\_after](#input\_ao\_rule\_section\_id\_to\_start\_after) | Always-On: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_apc_rule_section_id_to_start_after"></a> [apc\_rule\_section\_id\_to\_start\_after](#input\_apc\_rule\_section\_id\_to\_start\_after) | Application Control: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_atr_rule_section_id_to_start_after"></a> [atr\_rule\_section\_id\_to\_start\_after](#input\_atr\_rule\_section\_id\_to\_start\_after) | App Tenant Restriction: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_cc_rule_section_id_to_start_after"></a> [cc\_rule\_section\_id\_to\_start\_after](#input\_cc\_rule\_section\_id\_to\_start\_after) | Client Connectivity: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_config_dir"></a> [config\_dir](#input\_config\_dir) | Directory holding the exported config\_data/*.json files, using the default<br/>filenames `catocli export` writes (global\_ip\_ranges.json, socket\_sites.json,<br/>all\_ifw\_rules\_and\_sections.json, ...). Any file not present in the directory<br/>is simply skipped -- deploy one, several, or all config types. Set to null and<br/>use config\_files to point at individual files instead. | `string` | `null` | no |
| <a name="input_config_files"></a> [config\_files](#input\_config\_files) | Per-type overrides of the source file path, keyed by canonical config type.<br/>Three-state resolution per key:<br/>  - "<path>" : read that explicit file (overrides config\_dir).<br/>  - null     : SKIP this type, even if config\_dir holds its default file.<br/>  - absent   : fall back to config\_dir/<default filename>.<br/>Keys are the canonical type names, e.g.:<br/>  config\_files = {<br/>    socket\_sites = "/abs/path/socket\_sites.json"   # explicit file<br/>    wf\_rules     = null                            # disable WAN Firewall on this target<br/>  }<br/>Valid keys: global\_ip\_ranges, custom\_applications, fqdn\_containers,<br/>ip\_range\_containers, mailing\_lists, webhooks, subscription\_groups,<br/>dhcp\_relay\_groups, allocated\_ips, socket\_sites, vsocket\_sites, ipsec\_sites,<br/>static\_hosts, interconnect\_sites, app\_connectors, private\_applications,<br/>groups, ao\_rules, amfh\_rules, atr\_rules, apc\_rules, cc\_rules, dia\_rules,<br/>ifw\_rules, lan\_fw\_rules, pa\_rules, rpf\_rules, ssia\_rules, swp\_rules, sb\_rules,<br/>st\_rules, ts\_rules, tls\_rules, wf\_rules, wnw\_rules. | `map(string)` | `{}` | no |
| <a name="input_dia_rule_section_id_to_start_after"></a> [dia\_rule\_section\_id\_to\_start\_after](#input\_dia\_rule\_section\_id\_to\_start\_after) | Dynamic IP Allocation: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_if_rule_section_id_to_start_after"></a> [if\_rule\_section\_id\_to\_start\_after](#input\_if\_rule\_section\_id\_to\_start\_after) | Internet Firewall: section id to start adding rules after (append ordering for brownfield). EFFECTIVE -- passed to the if-rules bulk module's cato\_bulk\_if\_move\_rule. Default null appends at end. | `string` | `null` | no |
| <a name="input_import_all_from_ids"></a> [import\_all\_from\_ids](#input\_import\_all\_from\_ids) | Blanket brownfield import toggle for the WHOLE tenant. true = adopt every existing object by id (import-everything mode): all 18 policy families (bypassing import\_from\_ids), native PA sections, and all Tier 0/1 dependency + site objects. false (default) = defer to import\_from\_ids per policy family; Tier 0/1 objects create (set true to adopt them too). Requires Terraform >= 1.16.0. | `bool` | `false` | no |
| <a name="input_import_from_ids"></a> [import\_from\_ids](#input\_import\_from\_ids) | Per-family brownfield import toggle. Valid keys are the 18 policy-family (*\_rules) keys ONLY (ifw\_rules, wf\_rules, ...), matching those config\_files keys exactly; Tier 0/1 keys are not accepted (adopt Tier 0/1 via import\_all\_from\_ids). true = adopt that family's existing objects by id instead of creating them. Requires Terraform >= 1.16.0. Absent/false = normal create. Ignored for every family when import\_all\_from\_ids = true. | `map(bool)` | `{}` | no |
| <a name="input_lan_fw_rule_section_id_to_start_after"></a> [lan\_fw\_rule\_section\_id\_to\_start\_after](#input\_lan\_fw\_rule\_section\_id\_to\_start\_after) | LAN Firewall: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_pa_rule_section_id_to_start_after"></a> [pa\_rule\_section\_id\_to\_start\_after](#input\_pa\_rule\_section\_id\_to\_start\_after) | Private Access: section id to start adding rules after. NO-OP today (this family has no cato\_bulk\_*\_move\_rule resource); reserved for interface parity. | `string` | `null` | no |
| <a name="input_rpf_rule_section_id_to_start_after"></a> [rpf\_rule\_section\_id\_to\_start\_after](#input\_rpf\_rule\_section\_id\_to\_start\_after) | Remote Port Forward: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_sb_rule_section_id_to_start_after"></a> [sb\_rule\_section\_id\_to\_start\_after](#input\_sb\_rule\_section\_id\_to\_start\_after) | Socket Bypass: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_ssia_rule_section_id_to_start_after"></a> [ssia\_rule\_section\_id\_to\_start\_after](#input\_ssia\_rule\_section\_id\_to\_start\_after) | SDP Static IP Allocation: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_st_rule_section_id_to_start_after"></a> [st\_rule\_section\_id\_to\_start\_after](#input\_st\_rule\_section\_id\_to\_start\_after) | Split Tunnel: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_swp_rule_section_id_to_start_after"></a> [swp\_rule\_section\_id\_to\_start\_after](#input\_swp\_rule\_section\_id\_to\_start\_after) | Site Web Proxy: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_tls_rule_section_id_to_start_after"></a> [tls\_rule\_section\_id\_to\_start\_after](#input\_tls\_rule\_section\_id\_to\_start\_after) | TLS Inspection: section id to start adding rules after (append ordering for brownfield). EFFECTIVE -- passed to the tls-rules bulk module's cato\_bulk\_tls\_move\_rule. Default null appends at end. | `string` | `null` | no |
| <a name="input_ts_rule_section_id_to_start_after"></a> [ts\_rule\_section\_id\_to\_start\_after](#input\_ts\_rule\_section\_id\_to\_start\_after) | Terminal Server: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity. | `string` | `null` | no |
| <a name="input_webhook_default_auth"></a> [webhook\_default\_auth](#input\_webhook\_default\_auth) | INTERIM placeholder auth for webhooks that have no webhook\_secrets entry.<br/>The cato\_webhook resource requires exactly one of basic/bearer/custom and has<br/>no NO\_AUTH input (NoAuth is an output-only type), so NO\_AUTH webhooks cannot<br/>be expressed today -- they (and any webhook lacking a real secret) are created<br/>with this placeholder custom header until the provider gains NO\_AUTH support.<br/>NOTE: this means a NO\_AUTH webhook will send this extra header on every call;<br/>override it or supply a real webhook\_secrets entry for production use. | <pre>object({<br/>    basic  = optional(object({ username = string, password = string }))<br/>    bearer = optional(object({ bearer_token = string }))<br/>    custom = optional(object({ name = string, value = string }))<br/>  })</pre> | <pre>{<br/>  "custom": {<br/>    "name": "X-Cato-Webhook-Placeholder",<br/>    "value": "placeholder"<br/>  }<br/>}</pre> | no |
| <a name="input_webhook_secrets"></a> [webhook\_secrets](#input\_webhook\_secrets) | Auth secrets for webhooks, keyed by webhook name (matching webhooks.json).<br/>The webhook export is credential-free, so the secret auth material is supplied<br/>here (set in a gitignored *.tfvars). NO\_AUTH webhooks need NO entry. Provide<br/>exactly one of basic / bearer / custom per entry, matching the webhook's authType:<br/>  webhook\_secrets = {<br/>    "My Basic Hook"  = { basic  = { username = "u", password = "p" } }<br/>    "My Bearer Hook" = { bearer = { bearer\_token = "t" } }<br/>    "My Custom Hook" = { custom = { name = "x-api-key", value = "secret" } }<br/>  }<br/>A non-NO\_AUTH webhook without an entry is created with webhook\_default\_auth. | <pre>map(object({<br/>    basic  = optional(object({ username = string, password = string }))<br/>    bearer = optional(object({ bearer_token = string }))<br/>    custom = optional(object({ name = string, value = string }))<br/>  }))</pre> | `{}` | no |
| <a name="input_wf_rule_section_id_to_start_after"></a> [wf\_rule\_section\_id\_to\_start\_after](#input\_wf\_rule\_section\_id\_to\_start\_after) | WAN Firewall: section id to start adding rules after (append ordering for brownfield). EFFECTIVE -- passed to the wf-rules bulk module's cato\_bulk\_wf\_move\_rule. Default null appends at end. | `string` | `null` | no |
| <a name="input_wifi_ssid_passkeys"></a> [wifi\_ssid\_passkeys](#input\_wifi\_ssid\_passkeys) | Wi-Fi PSK passkeys keyed "<site name>:<ssid name>". Required for every PSK SSID in socket\_sites.json (Cato never exports passkeys). | `map(string)` | `{}` | no |
| <a name="input_wnw_rule_section_id_to_start_after"></a> [wnw\_rule\_section\_id\_to\_start\_after](#input\_wnw\_rule\_section\_id\_to\_start\_after) | WAN Network: section id to start adding rules after (append ordering for brownfield). EFFECTIVE -- passed to the wnw-rules bulk module's cato\_bulk\_wnw\_move\_rule. Default null appends at end. | `string` | `null` | no |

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
| <a name="output_groups_skipped_empty"></a> [groups\_skipped\_empty](#output\_groups\_skipped\_empty) | Group names omitted because they have 0 members -- cato\_group requires >= 1 member, so an empty group cannot be managed by the provider. |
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
| <a name="output_wifi_ssids"></a> [wifi\_ssids](#output\_wifi\_ssids) | Wi-Fi SSIDs by "<site>:<ssid>" -> id (created inside the socket-bulk-sites module). |
<!-- END_TF_DOCS -->
