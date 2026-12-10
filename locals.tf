# =============================================================================
# Config resolution
# -----------------------------------------------------------------------------
# Each config type resolves a source path in three states (var.config_files
# distinguishes "key set to null" from "key absent" via contains(keys(...))):
#   - key => "<path>"  : read that explicit file
#   - key => null      : SKIP this type, even if config_dir holds its default file
#   - key absent       : fall back to "${var.config_dir}/<default filename>"
# A type whose resolved path is null or does not exist is simply absent -- its
# native resources read an empty list/object and its submodule is count = 0.
# No file() is ever read for a missing type, so any subset of the JSON files
# (one, several, or all) can be supplied without error.
# =============================================================================
locals {
  # Canonical config type -> default filename (the names `catocli export` writes).
  config_filenames = {
    # Tier 0 -- dependencies
    global_ip_ranges    = "global_ip_ranges.json"
    custom_applications = "custom_applications.json"
    fqdn_containers     = "fqdn_containers.json"
    ip_range_containers = "ip_range_containers.json"
    mailing_lists       = "mailing_lists.json"
    webhooks            = "webhooks.json"
    subscription_groups = "subscription_groups.json"
    dhcp_relay_groups   = "dhcp_relay_groups.json"
    allocated_ips       = "allocated_ips.json"
    # Tier 1 -- configs
    socket_sites         = "socket_sites.json"
    vsocket_sites        = "vsocket_sites.json"
    ipsec_sites          = "ipsec_sites.json"
    static_hosts         = "static_hosts.json"
    interconnect_sites   = "interconnect_sites.json"
    app_connectors       = "app_connectors.json"
    private_applications = "private_applications.json"
    groups               = "groups.json"
    # Tier 2 -- policy families
    ao_rules     = "all_ao_rules_and_sections.json"
    amfh_rules   = "all_amfh_rules_and_sections.json"
    atr_rules    = "all_atr_rules_and_sections.json"
    apc_rules    = "all_apc_rules_and_sections.json"
    cc_rules     = "all_cc_rules_and_sections.json"
    dia_rules    = "all_dia_rules_and_sections.json"
    ifw_rules    = "all_ifw_rules_and_sections.json"
    lan_fw_rules = "all_lan_fw_rules_and_sections.json"
    pa_rules     = "all_pa_rules_and_sections.json"
    rpf_rules    = "all_rpf_rules_and_sections.json"
    ssia_rules   = "all_ssia_rules_and_sections.json"
    swp_rules    = "all_swp_rules_and_sections.json"
    sb_rules     = "all_sb_rules_and_sections.json"
    st_rules     = "all_st_rules_and_sections.json"
    ts_rules     = "all_ts_rules_and_sections.json"
    tls_rules    = "all_tls_rules_and_sections.json"
    wf_rules     = "all_wf_rules_and_sections.json"
    wnw_rules    = "all_wnw_rules_and_sections.json"
  }

  # Resolved source path per type (null = disabled / no default folder).
  config_paths = {
    for k, fname in local.config_filenames :
    k => (
      contains(keys(var.config_files), k)
      ? var.config_files[k]                                            # explicit path, or null to skip
      : (var.config_dir != null ? "${var.config_dir}/${fname}" : null) # else config_dir default
    )
  }

  # Is a readable file present for this type?
  present = {
    for k, p in local.config_paths :
    k => p != null && fileexists(p)
  }

  # Decoded JSON for each present type, else a shape-correct empty fallback. The
  # tier files read `local.cfg.<type>` instead of jsondecode(file(...)) directly,
  # so a missing file never triggers a file() error. Built as an explicit object
  # (not a for-loop) so each type keeps its own fallback shape: list-type configs
  # -> []; site-wrapped exports -> {sites=[]}; app_connectors -> {connectors=[]};
  # policy families -> {data={policy={}}} (so inline policy_enabled reads try() to
  # null cleanly).
  cfg = {
    # Tier 0
    global_ip_ranges    = try(jsondecode(file(local.config_paths.global_ip_ranges)), [])
    custom_applications = try(jsondecode(file(local.config_paths.custom_applications)), [])
    fqdn_containers     = try(jsondecode(file(local.config_paths.fqdn_containers)), [])
    ip_range_containers = try(jsondecode(file(local.config_paths.ip_range_containers)), [])
    mailing_lists       = try(jsondecode(file(local.config_paths.mailing_lists)), [])
    webhooks            = try(jsondecode(file(local.config_paths.webhooks)), [])
    subscription_groups = try(jsondecode(file(local.config_paths.subscription_groups)), [])
    dhcp_relay_groups   = try(jsondecode(file(local.config_paths.dhcp_relay_groups)), [])
    allocated_ips       = try(jsondecode(file(local.config_paths.allocated_ips)), [])
    # Tier 1
    socket_sites         = try(jsondecode(file(local.config_paths.socket_sites)), { sites = [] })
    vsocket_sites        = try(jsondecode(file(local.config_paths.vsocket_sites)), { sites = [] })
    ipsec_sites          = try(jsondecode(file(local.config_paths.ipsec_sites)), { sites = [] })
    interconnect_sites   = try(jsondecode(file(local.config_paths.interconnect_sites)), { sites = [] })
    static_hosts         = try(jsondecode(file(local.config_paths.static_hosts)), [])
    app_connectors       = try(jsondecode(file(local.config_paths.app_connectors)), { connectors = [] })
    private_applications = try(jsondecode(file(local.config_paths.private_applications)), [])
    groups               = try(jsondecode(file(local.config_paths.groups)), [])
    # Tier 2 (policy families)
    ao_rules     = try(jsondecode(file(local.config_paths.ao_rules)), { data = { policy = {} } })
    amfh_rules   = try(jsondecode(file(local.config_paths.amfh_rules)), { data = { policy = {} } })
    atr_rules    = try(jsondecode(file(local.config_paths.atr_rules)), { data = { policy = {} } })
    apc_rules    = try(jsondecode(file(local.config_paths.apc_rules)), { data = { policy = {} } })
    cc_rules     = try(jsondecode(file(local.config_paths.cc_rules)), { data = { policy = {} } })
    dia_rules    = try(jsondecode(file(local.config_paths.dia_rules)), { data = { policy = {} } })
    ifw_rules    = try(jsondecode(file(local.config_paths.ifw_rules)), { data = { policy = {} } })
    lan_fw_rules = try(jsondecode(file(local.config_paths.lan_fw_rules)), { data = { policy = {} } })
    pa_rules     = try(jsondecode(file(local.config_paths.pa_rules)), { data = { policy = {} } })
    rpf_rules    = try(jsondecode(file(local.config_paths.rpf_rules)), { data = { policy = {} } })
    ssia_rules   = try(jsondecode(file(local.config_paths.ssia_rules)), { data = { policy = {} } })
    swp_rules    = try(jsondecode(file(local.config_paths.swp_rules)), { data = { policy = {} } })
    sb_rules     = try(jsondecode(file(local.config_paths.sb_rules)), { data = { policy = {} } })
    st_rules     = try(jsondecode(file(local.config_paths.st_rules)), { data = { policy = {} } })
    ts_rules     = try(jsondecode(file(local.config_paths.ts_rules)), { data = { policy = {} } })
    tls_rules    = try(jsondecode(file(local.config_paths.tls_rules)), { data = { policy = {} } })
    wf_rules     = try(jsondecode(file(local.config_paths.wf_rules)), { data = { policy = {} } })
    wnw_rules    = try(jsondecode(file(local.config_paths.wnw_rules)), { data = { policy = {} } })
  }
}
