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
