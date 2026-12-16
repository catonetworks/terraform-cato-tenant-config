# =============================================================================
# Tier 0 / Tier 1 brownfield import — embedded, toggle-driven
# -----------------------------------------------------------------------------
# Adopts the tenant's existing NATIVE account objects (Tier 0 dependencies) and
# SITE objects (Tier 1, incl. the socket-site submodule tree) into state instead
# of creating them, so `import_all_from_ids = true` adopts the WHOLE tenant in
# one apply -- the 18 policy families via their bulk modules' embedded imports
# (see 2-policies.tf), and everything here. No root migration.tf required.
#
# Every block is gated on var.import_all_from_ids: when false (default) each
# for_each is {} => no imports, normal create. The for_each/id expressions mirror
# each resource's own for_each (and the hand-maintained migration.tf.parked) so
# import keys line up 1:1 with the resource instances; ids come from the same
# config_data export the module already consumes (local.cfg.* / module locals).
#
# SCOPE: Tier 0 + Tier 1 only. Policy families are imported inside their bulk
# modules (import_from_ids / import_all_from_ids via local.policy_import_from_ids);
# the native PA sections are imported in 2-policies.tf. Synthetic resources
# (cato_bulk_*_move_rule, terraform_data guards, policy singletons) and the
# placeholder "Default Section" have no live id and are always created.
# =============================================================================

locals {
  # Socket-site export, re-derived here into the same per-interface/range/SSID
  # keys the socket-site submodule tree uses, so the deep-module import `to`
  # addresses below line up with the created resources exactly. Sourced from the
  # module's decoded config (local.cfg.socket_sites), NOT a second file() read.
  _import_socket_sites = try(local.cfg.socket_sites.sites, [])

  _import_wan = merge([
    for s in local._import_socket_sites : {
      for w in try(s.wan_interfaces, []) :
      "${s.name}|${w.index}" => {
        site_name = s.name
        key       = w.index
        import_id = w.id
        is_lte    = w.index == "LTE"
      }
    }
  ]...)

  _import_lan_regular = merge([
    for s in local._import_socket_sites : {
      for l in try(s.lan_interfaces, []) :
      "${s.name}|${l.index}" => {
        site_name = s.name
        key       = l.index
        import_id = l.id
      } if !try(l.default_lan, false) && try(l.dest_type, "") != "LAN_LAG_MEMBER" && try(l.id, null) != null && try(l.id, "") != ""
    }
  ]...)

  _import_lag_members = merge([
    for s in local._import_socket_sites : {
      for l in try(s.lan_interfaces, []) :
      "${s.name}|${l.index}" => {
        site_name = s.name
        key       = l.index
        import_id = "${s.id}:${l.index}" # lan.id is null for LAG members -- compute it
      } if try(l.dest_type, "") == "LAN_LAG_MEMBER"
    }
  ]...)

  _import_default_ranges = merge([
    for s in local._import_socket_sites : {
      for idx, nr in flatten([
        for l in try(s.lan_interfaces, []) : [
          for nr in try(l.network_ranges, []) : nr
          if !try(nr.native_range, false)
        ]
      ]) :
      "${s.name}|${nr.name}_${idx}" => {
        site_name = s.name
        key       = "${nr.name}_${idx}"
        import_id = nr.id
      }
    }
  ]...)

  _import_ssids = merge([
    for s in local._import_socket_sites : {
      for ssid in try(s.wifi_ssids, []) :
      "${s.name}|${ssid.name}" => {
        site_name = s.name
        key       = ssid.name
        import_id = ssid.id
      }
    }
  ]...)
}

# =============================================================================
# TIER 0 — native account dependencies (0-dependencies.tf)
# =============================================================================

# Global-IP-ranges singleton (count = this[0]); ignores the id and hydrates the
# whole account range set, so any placeholder works.
import {
  for_each = var.import_all_from_ids && length(local.global_ip_ranges) > 0 ? { "0" = 0 } : {}
  to       = cato_global_ip_ranges.this[each.value]
  id       = "account"
}

import {
  for_each = var.import_all_from_ids ? { for a in local.custom_applications : a.name => a } : {}
  to       = cato_custom_application.this[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for c in local.fqdn_containers : c.name => c } : {}
  to       = cato_fqdn_container.this[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for c in local.ip_range_containers : c.name => c } : {}
  to       = cato_ip_address_range_container.this[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? {
    for m in local.mailing_lists : m.name => m
    if length(try(m.address, [])) > 0 || length(try(m.admin, [])) > 0
  } : {}
  to = cato_mailing_list.this[each.key]
  id = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for s in local.subscription_groups : s.name => s } : {}
  to       = cato_subscription_group.this[each.key]
  id       = each.value.id
}

# cato_webhook is split into .root (reference no other) and .related (reference a
# root); import each partition into its matching resource (keys = webhook name).
import {
  for_each = var.import_all_from_ids ? local.webhook_roots : {}
  to       = cato_webhook.root[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? local.webhook_related : {}
  to       = cato_webhook.related[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for d in local.dhcp_relay_groups : d.name => d } : {}
  to       = cato_dhcp_relay_group.this[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for a in local.allocated_ips : a.name => a } : {}
  to       = cato_allocated_ip.this[each.key]
  id       = each.value.ip
}

# =============================================================================
# TIER 1 — sites / app-connectors / groups (1-configs.tf + sites submodule)
# =============================================================================

# Static hosts: composite "<site-id>/<host-id>" import ids.
import {
  for_each = var.import_all_from_ids ? { for h in local.static_hosts : "${h.site_name}:${h.name}" => h } : {}
  to       = cato_static_host.this[each.key]
  id       = "${each.value.site_id}/${each.value.id}"
}

# ---- Socket sites + their interfaces / ranges / SSIDs (sites submodule tree) ----
import {
  for_each = var.import_all_from_ids ? { for s in local._import_socket_sites : s.name => s } : {}
  to       = module.sites[0].module.socket-site[each.key].cato_socket_site.site
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for k, v in local._import_wan : k => v if !v.is_lte } : {}
  to       = module.sites[0].module.socket-site[each.value.site_name].cato_wan_interface.wan[each.value.key]
  id       = each.value.import_id
}

import {
  for_each = var.import_all_from_ids ? { for k, v in local._import_wan : k => v if v.is_lte } : {}
  to       = module.sites[0].module.socket-site[each.value.site_name].cato_wan_interface.wan_lte[each.value.key]
  id       = each.value.import_id
}

import {
  for_each = var.import_all_from_ids ? local._import_lan_regular : {}
  to       = module.sites[0].module.socket-site[each.value.site_name].module.lan_interfaces[each.value.key].cato_lan_interface.interface[each.value.key]
  id       = each.value.import_id
}

import {
  for_each = var.import_all_from_ids ? local._import_lag_members : {}
  to       = module.sites[0].module.socket-site[each.value.site_name].cato_lan_interface_lag_member.lag_lan_members[each.value.key]
  id       = each.value.import_id
}

import {
  for_each = var.import_all_from_ids ? local._import_default_ranges : {}
  to       = module.sites[0].module.socket-site[each.value.site_name].cato_network_range.default_interface_ranges[each.value.key]
  id       = each.value.import_id
}

import {
  for_each = var.import_all_from_ids ? local._import_ssids : {}
  to       = module.sites[0].module.socket-site[each.value.site_name].cato_wifi_ssid.this[each.value.key]
  id       = each.value.import_id
}

# ---- vSocket sites + their non-native network ranges (native in this module) ----
import {
  for_each = var.import_all_from_ids ? { for s in local.vsocket_sites_data : s.name => s } : {}
  to       = cato_socket_site.vsocket[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for k, r in local.vsocket_network_ranges : k => r if try(r.id, null) != null } : {}
  to       = cato_network_range.vsocket[each.key]
  id       = each.value.id
}

# ---- IPSec / Cloud-Interconnect sites ----
import {
  for_each = var.import_all_from_ids ? { for s in local.ipsec_sites_data : s.name => s } : {}
  to       = cato_ipsec_site.this[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for s in local.interconnect_sites_data : s.name => s } : {}
  to       = cato_cloud_interconnect_site.this[each.key]
  id       = each.value.id
}

# ---- App connectors / private applications ----
import {
  for_each = var.import_all_from_ids ? { for c in local.app_connectors : c.name => c } : {}
  to       = cato_app_connector.this[each.key]
  id       = each.value.id
}

import {
  for_each = var.import_all_from_ids ? { for p in local.private_applications : p.name => p } : {}
  to       = cato_private_app.this[each.key]
  id       = each.value.id
}

# ---- Groups (members>0 mirrors migration.tf.parked; memberless groups create) ----
import {
  for_each = var.import_all_from_ids ? { for g in local.groups : g.name => g if length(try(g.members, [])) > 0 } : {}
  to       = cato_group.this[each.key]
  id       = each.value.id
}
