# =============================================================================
# Inputs
# =============================================================================

## Config source

variable "config_dir" {
  description = <<-EOT
    Directory holding the exported config_data/*.json files, using the default
    filenames `catocli export` writes (global_ip_ranges.json, socket_sites.json,
    all_ifw_rules_and_sections.json, ...). Any file not present in the directory
    is simply skipped -- deploy one, several, or all config types. Set to null and
    use config_files to point at individual files instead.
  EOT
  type        = string
  default     = null
}

variable "config_files" {
  description = <<-EOT
    Per-type overrides of the source file path, keyed by canonical config type.
    Three-state resolution per key:
      - "<path>" : read that explicit file (overrides config_dir).
      - null     : SKIP this type, even if config_dir holds its default file.
      - absent   : fall back to config_dir/<default filename>.
    Keys are the canonical type names, e.g.:
      config_files = {
        socket_sites = "/abs/path/socket_sites.json"   # explicit file
        wf_rules     = null                            # disable WAN Firewall on this target
      }
    Valid keys: global_ip_ranges, custom_applications, fqdn_containers,
    ip_range_containers, mailing_lists, webhooks, subscription_groups,
    dhcp_relay_groups, allocated_ips, socket_sites, vsocket_sites, ipsec_sites,
    static_hosts, interconnect_sites, app_connectors, private_applications,
    groups, ao_rules, amfh_rules, atr_rules, apc_rules, cc_rules, dia_rules,
    ifw_rules, lan_fw_rules, pa_rules, rpf_rules, ssia_rules, swp_rules, sb_rules,
    st_rules, ts_rules, tls_rules, wf_rules, wnw_rules.
  EOT
  type        = map(string)
  default     = {}

  validation {
    condition = alltrue([
      for k in keys(var.config_files) : contains([
        "global_ip_ranges", "custom_applications", "fqdn_containers", "ip_range_containers",
        "mailing_lists", "webhooks", "subscription_groups", "dhcp_relay_groups", "allocated_ips",
        "socket_sites", "vsocket_sites", "ipsec_sites", "static_hosts", "interconnect_sites",
        "app_connectors", "private_applications", "groups",
        "ao_rules", "amfh_rules", "atr_rules", "apc_rules", "cc_rules", "dia_rules", "ifw_rules",
        "lan_fw_rules", "pa_rules", "rpf_rules", "ssia_rules", "swp_rules", "sb_rules", "st_rules",
        "ts_rules", "tls_rules", "wf_rules", "wnw_rules",
      ], k)
    ])
    error_message = "config_files keys must be canonical config type names (see the variable description for the full list)."
  }
}

## Secrets (never present in config_data)

variable "webhook_secrets" {
  description = <<-EOT
    Auth secrets for webhooks, keyed by webhook name (matching webhooks.json).
    The webhook export is credential-free, so the secret auth material is supplied
    here (set in a gitignored *.tfvars). NO_AUTH webhooks need NO entry. Provide
    exactly one of basic / bearer / custom per entry, matching the webhook's authType:
      webhook_secrets = {
        "My Basic Hook"  = { basic  = { username = "u", password = "p" } }
        "My Bearer Hook" = { bearer = { bearer_token = "t" } }
        "My Custom Hook" = { custom = { name = "x-api-key", value = "secret" } }
      }
    A non-NO_AUTH webhook without an entry is created with webhook_default_auth.
  EOT
  type = map(object({
    basic  = optional(object({ username = string, password = string }))
    bearer = optional(object({ bearer_token = string }))
    custom = optional(object({ name = string, value = string }))
  }))
  default   = {}
  sensitive = true
}

variable "webhook_default_auth" {
  description = <<-EOT
    INTERIM placeholder auth for webhooks that have no webhook_secrets entry.
    The cato_webhook resource requires exactly one of basic/bearer/custom and has
    no NO_AUTH input (NoAuth is an output-only type), so NO_AUTH webhooks cannot
    be expressed today -- they (and any webhook lacking a real secret) are created
    with this placeholder custom header until the provider gains NO_AUTH support.
    NOTE: this means a NO_AUTH webhook will send this extra header on every call;
    override it or supply a real webhook_secrets entry for production use.
  EOT
  type = object({
    basic  = optional(object({ username = string, password = string }))
    bearer = optional(object({ bearer_token = string }))
    custom = optional(object({ name = string, value = string }))
  })
  default   = { custom = { name = "X-Cato-Webhook-Placeholder", value = "placeholder" } }
  sensitive = true
}

variable "wifi_ssid_passkeys" {
  description = "Wi-Fi PSK passkeys keyed \"<site name>:<ssid name>\". Required for every PSK SSID in socket_sites.json (Cato never exports passkeys)."
  type        = map(string)
  default     = {}
  sensitive   = true
}

## Empty-data guards (passed through to the bulk submodules)

variable "allow_empty_sites" {
  description = <<-EOT
    Allow the socket-sites submodule to proceed when socket_sites.json resolves to 0 sites
    (e.g. a vSocket-only tenant, or a greenfield/teardown run). Default true. Set false to
    re-arm the submodule's guard, which aborts on 0 sites so a truncated or wrong-tenant export
    cannot silently destroy every live socket site.
  EOT
  type        = bool
  default     = true
}

variable "allow_empty_policy" {
  description = <<-EOT
    Allow each bulk policy-family submodule to proceed when its rules list is empty
    (greenfield/teardown, or a config_data subset that omits a family). Default true. Set false
    to re-arm each family's guard, which aborts on 0 rules so a truncated or wrong-tenant export
    cannot wipe a live policy. NOTE: the Internet Firewall bulk module (bulk-if-rules 0.0.13) does
    not expose this toggle, so ifw is always governed by that module's own default.
  EOT
  type        = bool
  default     = true
}

## Brownfield import toggle (per policy family; passed through to the bulk submodules)
#
# Per-family switch to ADOPT a family's existing objects into state by their Cato id
# (read from the same export JSON) instead of creating them -- for pointing this module
# at a tenant that already holds the config. Keyed by family prefix (e.g. "ifw", "wf").
# Absent/false for a family = normal create. Requires Terraform >= 1.16.0, because the
# import blocks live INSIDE the bulk submodules (import blocks in a child module).
#
# Valid keys are the 18 POLICY-FAMILY (*_rules) keys ONLY -- ao_rules, amfh_rules,
# atr_rules, apc_rules, cc_rules, dia_rules, ifw_rules, lan_fw_rules, pa_rules,
# rpf_rules, ssia_rules, swp_rules, sb_rules, st_rules, ts_rules, tls_rules, wf_rules,
# wnw_rules -- matching those config_files keys exactly. Tier 0/1 config_files keys
# (sites, groups, app connectors, ...) are NOT accepted here; adopt Tier 0/1 objects
# with import_all_from_ids = true. All 18 families are wired to their bulk module's
# import_from_ids toggle.
#
# PRECEDENCE: var.import_all_from_ids (below) wins. When it is true every family
# imports and this per-family map is NOT consulted. When it is false/unset, each
# family reads this map (absent/false = normal create).
variable "import_from_ids" {
  description = "Per-family brownfield import toggle. Valid keys are the 18 policy-family (*_rules) keys ONLY (ifw_rules, wf_rules, ...), matching those config_files keys exactly; Tier 0/1 keys are not accepted (adopt Tier 0/1 via import_all_from_ids). true = adopt that family's existing objects by id instead of creating them. Requires Terraform >= 1.16.0. Absent/false = normal create. Ignored for every family when import_all_from_ids = true."
  type        = map(bool)
  default     = {}
}

# Blanket brownfield-import switch for the WHOLE tenant -- the "import everything
# from config_dir" mode. When true, every adoptable object is imported from its
# existing Cato id (read from the export) instead of created: all 18 policy
# families (bypassing the per-family import_from_ids map), the native PA sections,
# AND every Tier 0 dependency + Tier 1 site object (see 3-import.tf). WITHOUT having
# to enumerate anything. When false (default), per-family var.import_from_ids decides
# the policy families and Tier 0/1 objects are created (set this to true to adopt
# them too). Requires Terraform >= 1.16.0. Synthetic resources (cato_bulk_*_move_rule,
# guards, policy singletons) and placeholder "Default Section" always create.
variable "import_all_from_ids" {
  description = "Blanket brownfield import toggle for the WHOLE tenant. true = adopt every existing object by id (import-everything mode): all 18 policy families (bypassing import_from_ids), native PA sections, and all Tier 0/1 dependency + site objects. false (default) = defer to import_from_ids per policy family; Tier 0/1 objects create (set true to adopt them too). Requires Terraform >= 1.16.0."
  type        = bool
  default     = false
}

## Section positioning (per policy family; passed through to the bulk submodules)
#
# Optional "start adding this family's sections/rules AFTER this existing section id"
# control for brownfield append ordering, passed down to each family's bulk module as
# section_id_to_start_after. Default null = append at the end of the policy (no change).
#
# EFFECTIVE TODAY on only 4 families -- if, tls, wf, wnw -- whose provider
# cato_bulk_*_move_rule resource exposes section_to_start_after_id. The other 14 vars
# are accepted for interface parity but are NO-OPS until the provider adds section
# positioning to their move-rule resources (the bulk modules declare the input as a
# reserved stub). See 2-policies.tf.

variable "ao_rule_section_id_to_start_after" {
  description = "Always-On: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "amfh_rule_section_id_to_start_after" {
  description = "Anti-Malware File Hash: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "atr_rule_section_id_to_start_after" {
  description = "App Tenant Restriction: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "apc_rule_section_id_to_start_after" {
  description = "Application Control: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "cc_rule_section_id_to_start_after" {
  description = "Client Connectivity: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "dia_rule_section_id_to_start_after" {
  description = "Dynamic IP Allocation: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "if_rule_section_id_to_start_after" {
  description = "Internet Firewall: section id to start adding rules after (append ordering for brownfield). EFFECTIVE -- passed to the if-rules bulk module's cato_bulk_if_move_rule. Default null appends at end."
  type        = string
  default     = null
}

variable "lan_fw_rule_section_id_to_start_after" {
  description = "LAN Firewall: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "pa_rule_section_id_to_start_after" {
  description = "Private Access: section id to start adding rules after. NO-OP today (this family has no cato_bulk_*_move_rule resource); reserved for interface parity."
  type        = string
  default     = null
}

variable "rpf_rule_section_id_to_start_after" {
  description = "Remote Port Forward: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "ssia_rule_section_id_to_start_after" {
  description = "SDP Static IP Allocation: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "swp_rule_section_id_to_start_after" {
  description = "Site Web Proxy: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "sb_rule_section_id_to_start_after" {
  description = "Socket Bypass: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "st_rule_section_id_to_start_after" {
  description = "Split Tunnel: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "ts_rule_section_id_to_start_after" {
  description = "Terminal Server: section id to start adding rules after. NO-OP today (provider has no move-rule positioning for this family); reserved for interface parity."
  type        = string
  default     = null
}

variable "tls_rule_section_id_to_start_after" {
  description = "TLS Inspection: section id to start adding rules after (append ordering for brownfield). EFFECTIVE -- passed to the tls-rules bulk module's cato_bulk_tls_move_rule. Default null appends at end."
  type        = string
  default     = null
}

variable "wf_rule_section_id_to_start_after" {
  description = "WAN Firewall: section id to start adding rules after (append ordering for brownfield). EFFECTIVE -- passed to the wf-rules bulk module's cato_bulk_wf_move_rule. Default null appends at end."
  type        = string
  default     = null
}

variable "wnw_rule_section_id_to_start_after" {
  description = "WAN Network: section id to start adding rules after (append ordering for brownfield). EFFECTIVE -- passed to the wnw-rules bulk module's cato_bulk_wnw_move_rule. Default null appends at end."
  type        = string
  default     = null
}
