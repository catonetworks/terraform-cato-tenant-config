# -------------------------------------------------------------------------
# Tier 2 — Policies: the 18 bulk policy-family modules (catonetworks/bulk-*/cato)
# Each module reads its rules from config_data and depends on configs_ready.
# -------------------------------------------------------------------------

# WAN-network / remote-port-forward / allocated-ips read through dedicated path
# vars so an allocated-IP-remapped staging copy can be injected per target. When
# those vars are null (the default) the paths FOLLOW config_data_dir, exactly like
# every other file -- so `-var config_data_dir=<dir>` (and --config-dir) redirects
# them too.
locals {
  rpf_rules_json_file_path     = local.config_paths.rpf_rules
  wnw_rules_json_file_path     = local.config_paths.wnw_rules
  allocated_ips_json_file_path = local.config_paths.allocated_ips
}

# -------------------------------------------------------------------------
# Always-On — bulk module (catonetworks/bulk-ao-rules/cato)
# -------------------------------------------------------------------------
module "ao_rules" {
  count      = local.present.ao_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-ao-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-ao-rules"

  ao_rules_json_file_path = local.config_paths.ao_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.ao_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Anti-Malware File Hash — bulk module (catonetworks/bulk-amfh-rules/cato)
# -------------------------------------------------------------------------
module "amfh_rules" {
  count      = local.present.amfh_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-amfh-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-amfh-rules"

  amfh_rules_json_file_path = local.config_paths.amfh_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.amfh_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# App Tenant Restriction — bulk module (catonetworks/bulk-atr-rules/cato)
# -------------------------------------------------------------------------
module "atr_rules" {
  count      = local.present.atr_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-atr-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-atr-rules"

  atr_rules_json_file_path = local.config_paths.atr_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.atr_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Application Control — bulk module (catonetworks/bulk-app-control-rules/cato)
# -------------------------------------------------------------------------
module "apc_rules" {
  count      = local.present.apc_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-app-control-rules/cato"
  version = "0.0.6"
  # source = "../terraform-cato-bulk-app-control-rules"

  apc_rules_json_file_path = local.config_paths.apc_rules
  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled = try(one(values(local.cfg.apc_rules.data.policy)).policy.enabled, null)

  # Data Control sub-toggle (exported as "ENABLED"/"DISABLED" by catocli with the round-2 fix).
  policy_data_control_enabled = try(one(values(local.cfg.apc_rules.data.policy)).policy.policy_data_control_enabled == "ENABLED", false)
  allow_empty_policy          = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Client Connectivity — bulk module (catonetworks/bulk-cc-rules/cato)
# -------------------------------------------------------------------------
module "cc_rules" {
  count      = local.present.cc_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-cc-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-cc-rules"

  cc_rules_json_file_path = local.config_paths.cc_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.cc_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Dynamic IP Allocation — bulk module (catonetworks/bulk-dia-rules/cato)
# -------------------------------------------------------------------------
module "dia_rules" {
  count      = local.present.dia_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-dia-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-dia-rules"

  dia_rules_json_file_path = local.config_paths.dia_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.dia_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Internet Firewall — bulk module (catonetworks/bulk-if-rules/cato)
# -------------------------------------------------------------------------
module "if_rules" {
  count      = local.present.ifw_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-if-rules/cato"
  version = "0.0.15"
  # source = "../terraform-cato-bulk-if-rules"

  ifw_rules_json_file_path = local.config_paths.ifw_rules
}

# -------------------------------------------------------------------------
# Internet Firewall policy toggle — on/off carried from the export's policy.enabled (native resource; no bulk module for this type)
# -------------------------------------------------------------------------
# DISABLED: cato_if_policy is not yet published in the provider (ships in the
# next release after 2.0.1 / PR #241). Uncomment once that release is out.
# resource "cato_if_policy" "this" {
#   enabled    = try(one(values(local.cfg.ifw_rules.data.policy)).policy.enabled, true)
#   depends_on = [module.if_rules]
# }

# -------------------------------------------------------------------------
# LAN Firewall — bulk module (catonetworks/bulk-lan-fw-rules/cato)
# -------------------------------------------------------------------------
module "lan_fw_rules" {
  count      = local.present.lan_fw_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # Local override: sectionless-policy fix for cato_bulk_lf_move_rule (section "" = main policy).
  # Restore the registry source+version below once the fix is published.
  source  = "catonetworks/bulk-lan-fw-rules/cato"
  version = "0.0.4"
  # source = "../terraform-cato-bulk-lan-fw-rules"

  lan_fw_rules_json_file_path = local.config_paths.lan_fw_rules
  allow_empty_policy          = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# LAN Firewall policy toggle — on/off carried from the export's policy.enabled (native resource; no bulk module for this type)
# -------------------------------------------------------------------------
# DISABLED: cato_socket_lan_policy is not yet published in the provider (ships in
# the next release after 2.0.1 / PR #241). Uncomment once that release is out.
# resource "cato_socket_lan_policy" "this" {
#   enabled    = try(one(values(local.cfg.lan_fw_rules.data.policy)).policy.enabled, true)
#   depends_on = [module.lan_fw_rules]
# }

# -------------------------------------------------------------------------
# Private Access — bulk module (catonetworks/bulk-private-access/cato)
# -------------------------------------------------------------------------
module "pa_rules" {
  count = local.present.pa_rules ? 1 : 0
  # Depend on the sections (below) so ordering is sections-then-rules on create
  # and, crucially, rules-then-sections on DESTROY -- a section cannot be
  # deleted while it still holds rules ("Section is not empty"). PA is the only
  # family whose sections live at the root instead of inside the bulk module
  # (the 17 others wire cato_<fam>_rule depends_on cato_<fam>_section internally).
  depends_on = [terraform_data.configs_ready, cato_private_access_section.this]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-private-access/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-private-access"

  pa_rules_json_file_path = local.config_paths.pa_rules

  policy_enabled     = try(one(values(local.cfg.pa_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Private Access Sections — parsing config_data into a local + for_each (native resources; no bulk module for this type)
# -------------------------------------------------------------------------
locals {
  pa_sections = try(one(values(local.cfg.pa_rules.data.policy)).policy.sections, [])
}

resource "cato_private_access_section" "this" {
  for_each = { for s in local.pa_sections : s.section_name => s }

  at      = { position = "LAST_IN_POLICY" }
  section = { name = each.value.section_name }

  # NOTE: the dependency is declared on module.pa_rules (rules depend on
  # sections), NOT here. Depending on the module from the section would reverse
  # the destroy order and delete non-empty sections first.
}

# -------------------------------------------------------------------------
# Remote Port Forward — bulk module (catonetworks/bulk-rpf-rules/cato)
# -------------------------------------------------------------------------
module "rpf_rules" {
  count      = local.present.rpf_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-rpf-rules/cato"
  version = "0.0.6"
  # source = "../terraform-cato-bulk-rpf-rules"

  rpf_rules_json_file_path = local.rpf_rules_json_file_path

  policy_enabled      = try(one(values(local.cfg.rpf_rules.data.policy)).policy.enabled, null)
  allow_empty_policy  = var.allow_empty_policy
  allocated_ip_id_map = local.rpf_allocated_ip_id_map
}

# -------------------------------------------------------------------------
# Remote Port Forward Allocated-IP Resolution — parsing config_data into a local + for_each (native resources; no bulk module for this type)
# -------------------------------------------------------------------------
locals {
  rpf_allocated_ips_source = local.cfg.allocated_ips

  rpf_alloc_identity_by_name = {
    for a in local.rpf_allocated_ips_source :
    a.name => {
      description = try(a.description, "")
      pop         = a.popLocation.name
    }
  }

  # Distinct external-IP display names actually referenced by the RPF rules.
  rpf_rules_doc = local.cfg.rpf_rules
  rpf_referenced_alloc_names = toset(compact([
    for rw in try(local.rpf_rules_doc.data.policy.remotePortFwd.policy.rules, []) :
    try(rw.rule.externalIp.name, "")
  ]))

  # Only referenced names that have a known identity get a data-source lookup.
  rpf_alloc_lookups = {
    for name in local.rpf_referenced_alloc_names :
    name => local.rpf_alloc_identity_by_name[name]
    if contains(keys(local.rpf_alloc_identity_by_name), name)
  }
}

data "cato_allocatedIp" "rpf" {
  for_each = local.rpf_alloc_lookups

  # Deferred to apply when the allocations are still pending creation in
  # 0-dependencies (greenfield target), so a plan doesn't abort before they
  # exist; the postcondition still hard-enforces once they're created.
  depends_on = [cato_allocated_ip.this]

  description_filter  = [each.value.description]
  pop_location_filter = [each.value.pop]

  lifecycle {
    postcondition {
      condition = length(self.items) > 0
      error_message = format(
        "RPF rule references allocated IP %q, but no allocation with description %q in PoP %q exists on this tenant. Create/adopt the allocation (1-dependencies) before applying this policy.",
        each.key, each.value.description, each.value.pop,
      )
    }
  }
}

locals {
  rpf_allocated_ip_id_map = {
    for name, d in data.cato_allocatedIp.rpf :
    name => d.items[0].id
  }
}

# -------------------------------------------------------------------------
# SDP Static IP Allocation — bulk module (catonetworks/bulk-ssia-rules/cato)
# -------------------------------------------------------------------------
module "ssia_rules" {
  count      = local.present.ssia_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-ssia-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-ssia-rules"

  ssia_rules_json_file_path = local.config_paths.ssia_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.ssia_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Site Web Proxy — bulk module (catonetworks/bulk-swp-rules/cato)
# -------------------------------------------------------------------------
module "swp_rules" {
  count      = local.present.swp_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-swp-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-swp-rules"

  swp_rules_json_file_path = local.config_paths.swp_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.swp_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Socket Bypass — bulk module (catonetworks/bulk-sb-rules/cato)
# -------------------------------------------------------------------------
module "sb_rules" {
  count      = local.present.sb_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-sb-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-sb-rules"

  sb_rules_json_file_path = local.config_paths.sb_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.sb_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Split Tunnel — bulk module (catonetworks/bulk-st-rules/cato)
# -------------------------------------------------------------------------
module "st_rules" {
  count      = local.present.st_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-st-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-st-rules"

  st_rules_json_file_path = local.config_paths.st_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled     = try(one(values(local.cfg.st_rules.data.policy)).policy.enabled, null)
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# Terminal Server — bulk module (catonetworks/bulk-ts-rules/cato)
# -------------------------------------------------------------------------
module "ts_rules" {
  count      = local.present.ts_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-ts-rules/cato"
  version = "0.0.3"
  # source = "../terraform-cato-bulk-ts-rules"

  ts_rules_json_file_path = local.config_paths.ts_rules

  # Carry the source policy's on/off state across (null = leave unmanaged).
  policy_enabled = try(one(values(local.cfg.ts_rules.data.policy)).policy.enabled, null)

  # Greenfield family — no live rules yet; guard disabled deliberately.
  allow_empty_policy = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# TLS Inspection — bulk module (catonetworks/bulk-tls-rules/cato)
# -------------------------------------------------------------------------
module "tls_rules" {
  count      = local.present.tls_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-tls-rules/cato"
  version = "0.0.5"
  # source = "../terraform-cato-bulk-tls-rules"

  tls_rules_json_file_path = local.config_paths.tls_rules
  allow_empty_policy       = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# TLS Inspection policy toggle — on/off carried from the export's policy.enabled (native resource; no bulk module for this type)
# -------------------------------------------------------------------------
# cato_tls_inspect_policy is not yet published in the provider (ships in the next
# release after 2.0.1 / PR #241).
# resource "cato_tls_inspect_policy" "this" {
#   enabled    = try(one(values(local.cfg.tls_rules.data.policy)).policy.enabled, true)
#   depends_on = [module.tls_rules]
# }

# -------------------------------------------------------------------------
# WAN Firewall — bulk module (catonetworks/bulk-wf-rules/cato)
# -------------------------------------------------------------------------
module "wf_rules" {
  count      = local.present.wf_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-wf-rules/cato"
  version = "0.0.16"
  # source = "../terraform-cato-bulk-wf-rules"

  wf_rules_json_file_path = local.config_paths.wf_rules
  allow_empty_policy      = var.allow_empty_policy
}

# -------------------------------------------------------------------------
# WAN Firewall policy toggle — on/off carried from the export's policy.enabled (native resource; no bulk module for this type)
# -------------------------------------------------------------------------
# cato_wf_policy is not yet published in the provider (ships in the next release
# after 2.0.1 / PR #241).
# resource "cato_wf_policy" "this" {
#   enabled    = try(one(values(local.cfg.wf_rules.data.policy)).policy.enabled, true)
#   depends_on = [module.wf_rules]
# }

# -------------------------------------------------------------------------
# WAN Network — bulk module (catonetworks/bulk-wnw-rules/cato)
# -------------------------------------------------------------------------
module "wnw_rules" {
  count      = local.present.wnw_rules ? 1 : 0
  depends_on = [terraform_data.configs_ready]
  # TEMP (local-clone test until modules stabilize); restore the 2 lines below to publish:
  source  = "catonetworks/bulk-wnw-rules/cato"
  version = "0.0.5"
  # source = "../terraform-cato-bulk-wnw-rules"

  wnw_rules_json_file_path = local.wnw_rules_json_file_path

  policy_enabled      = try(one(values(local.cfg.wnw_rules.data.policy)).policy.enabled, null)
  allow_empty_policy  = var.allow_empty_policy
  allocated_ip_id_map = local.wnw_allocated_ip_id_map
}

# -------------------------------------------------------------------------
# WAN Network Allocated-IP Resolution — parsing config_data into a local + for_each (native resources; no bulk module for this type)
# -------------------------------------------------------------------------
locals {
  wnw_allocated_ips_source = local.cfg.allocated_ips

  wnw_alloc_identity_by_name = {
    for a in local.wnw_allocated_ips_source :
    a.name => {
      description = try(a.description, "")
      pop         = a.popLocation.name
    }
  }

  # Distinct allocation display names referenced across all NAT rules.
  wnw_rules_doc = local.cfg.wnw_rules
  wnw_referenced_alloc_names = toset(flatten([
    for rw in try(local.wnw_rules_doc.data.policy.wanNetwork.policy.rules, []) : [
      for ip in try(rw.rule.configuration.allocationIp, []) : try(ip.name, "")
    ]
  ]))

  wnw_alloc_lookups = {
    for name in local.wnw_referenced_alloc_names :
    name => local.wnw_alloc_identity_by_name[name]
    if name != "" && contains(keys(local.wnw_alloc_identity_by_name), name)
  }
}

data "cato_allocatedIp" "wnw" {
  for_each = local.wnw_alloc_lookups

  # Deferred to apply when the allocations are still pending creation in
  # 0-dependencies (greenfield target), so a plan doesn't abort before they
  # exist; the postcondition still hard-enforces once they're created.
  depends_on = [cato_allocated_ip.this]

  description_filter  = [each.value.description]
  pop_location_filter = [each.value.pop]

  lifecycle {
    postcondition {
      condition = length(self.items) > 0
      error_message = format(
        "WAN-network NAT rule references allocated IP %q, but no allocation with description %q in PoP %q exists on this tenant. Create/adopt the allocation (1-dependencies) before applying this policy.",
        each.key, each.value.description, each.value.pop,
      )
    }
  }
}

locals {
  wnw_allocated_ip_id_map = {
    for name, d in data.cato_allocatedIp.wnw :
    name => d.items[0].id
  }
}
