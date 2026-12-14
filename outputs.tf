## The following attributes are exported:

# -----------------------------------------------------------------------------
# Resolution / diagnostics
# -----------------------------------------------------------------------------
output "config_present" {
  description = "Map of config type -> bool: whether a readable source file was resolved (and therefore deployed) for each type."
  value       = local.present
}

output "config_paths" {
  description = "Map of config type -> resolved source file path (null when the type is skipped or has no default folder)."
  value       = local.config_paths
}

# -----------------------------------------------------------------------------
# Tier 0 -- dependencies (native account-level objects)
# -----------------------------------------------------------------------------
output "global_ip_ranges" {
  description = "The account's global IP ranges (name/ip_range/description), empty when none deployed."
  value       = try(cato_global_ip_ranges.this[0].ranges, [])
}

output "custom_applications" {
  description = "Custom applications by name -> id."
  value       = { for k, r in cato_custom_application.this : k => r.id }
}

output "fqdn_containers" {
  description = "FQDN containers by name -> id."
  value       = { for k, r in cato_fqdn_container.this : k => r.id }
}

output "ip_range_containers" {
  description = "IP address range containers by name -> id."
  value       = { for k, r in cato_ip_address_range_container.this : k => r.id }
}

output "mailing_lists" {
  description = "Mailing lists by name -> id."
  value       = { for k, r in cato_mailing_list.this : k => r.id }
}

output "webhooks" {
  description = "Webhooks (root + related) by name -> id."
  value       = { for k, r in merge(cato_webhook.root, cato_webhook.related) : k => r.id }
}

output "subscription_groups" {
  description = "Subscription groups by name -> id."
  value       = { for k, r in cato_subscription_group.this : k => r.id }
}

output "dhcp_relay_groups" {
  description = "DHCP relay groups by name -> id."
  value       = { for k, r in cato_dhcp_relay_group.this : k => r.id }
}

output "allocated_ips" {
  description = "Allocated IPs by source display name -> id."
  value       = { for k, r in cato_allocated_ip.this : k => r.id }
}

# -----------------------------------------------------------------------------
# Tier 1 -- configs (sites, connectors, apps, groups)
# -----------------------------------------------------------------------------
output "socket_sites" {
  description = "Full output object of the socket-bulk-sites submodule (null when no socket_sites config). Includes per-site ids, interfaces, and ranges."
  value       = one(module.sites[*])
}

output "socket_site_ids" {
  description = "Socket (physical) sites by name -> id, lifted from the socket-bulk-sites submodule."
  value       = { for n, s in try(one(module.sites[*]).socket_sites, {}) : n => s.id }
}

output "vsocket_sites" {
  description = "Cloud/vSocket placeholder sites by name -> site id."
  value       = { for name, s in cato_socket_site.vsocket : name => s.id }
}

output "vsocket_network_ranges" {
  description = "Network ranges inside vSocket placeholder sites, \"<site>:<range> (<subnet>)\" -> id."
  value       = { for k, r in cato_network_range.vsocket : k => r.id }
}

output "ipsec_sites" {
  description = "IPSec placeholder sites by name -> site id."
  value       = { for name, s in cato_ipsec_site.this : name => s.id }
}

output "interconnect_sites" {
  description = "Cloud Interconnect placeholder sites by name -> site id."
  value       = { for name, s in cato_cloud_interconnect_site.this : name => s.id }
}

output "static_host_ids" {
  description = "Static hosts by \"<site name>:<host name>\" -> id."
  value       = { for key, h in cato_static_host.this : key => h.id }
}

output "static_hosts_skipped_unmanaged_site" {
  description = "Hosts omitted because their site_name is not a managed socket/vSocket site."
  value       = local.skipped_static_hosts
}

output "wifi_ssids" {
  description = "Wi-Fi SSIDs by \"<site>:<ssid>\" -> id (created inside the socket-bulk-sites module)."
  value       = try(module.sites[0].wifi_ssids, {})
}

output "app_connectors" {
  description = "App connectors by name -> id."
  value       = { for k, c in cato_app_connector.this : k => c.id }
}

output "private_apps" {
  description = "Private applications by name -> id."
  value       = { for k, p in cato_private_app.this : k => p.id }
}

output "groups" {
  description = "Groups by name -> id."
  value       = { for k, g in cato_group.this : k => g.id }
}

output "groups_skipped_unmanaged_members" {
  description = "Group names omitted because a site-scoped member references a site/subnet/host not managed on this target."
  value       = local.skipped_groups
}

output "groups_skipped_empty" {
  description = "Group names omitted because they have 0 members -- cato_group requires >= 1 member, so an empty group cannot be managed by the provider."
  value       = local.skipped_groups_empty
}

# -----------------------------------------------------------------------------
# Tier 2 -- policy families (full submodule output object, null when absent)
# -----------------------------------------------------------------------------
output "private_access_sections" {
  description = "Private Access policy sections by section name -> id (root-managed; the other families manage sections inside their submodule)."
  value       = { for k, s in cato_private_access_section.this : k => s.id }
}

output "always_on" {
  description = "Always-On (bulk-ao-rules) submodule output; null when not deployed."
  value       = one(module.ao_rules[*])
}

output "anti_malware_file_hash" {
  description = "Anti-Malware File Hash (bulk-amfh-rules) submodule output; null when not deployed."
  value       = one(module.amfh_rules[*])
}

output "app_tenant_restriction" {
  description = "App Tenant Restriction (bulk-atr-rules) submodule output; null when not deployed."
  value       = one(module.atr_rules[*])
}

output "application_control" {
  description = "Application Control (bulk-app-control-rules) submodule output; null when not deployed."
  value       = one(module.apc_rules[*])
}

output "client_connectivity" {
  description = "Client Connectivity (bulk-cc-rules) submodule output; null when not deployed."
  value       = one(module.cc_rules[*])
}

output "dynamic_ip_allocation" {
  description = "Dynamic IP Allocation (bulk-dia-rules) submodule output; null when not deployed."
  value       = one(module.dia_rules[*])
}

output "internet_firewall" {
  description = "Internet Firewall (bulk-if-rules) submodule output; null when not deployed."
  value       = one(module.if_rules[*])
}

output "lan_firewall" {
  description = "LAN Firewall (bulk-lan-fw-rules) submodule output; null when not deployed."
  value       = one(module.lan_fw_rules[*])
}

output "private_access" {
  description = "Private Access (bulk-private-access) submodule output; null when not deployed."
  value       = one(module.pa_rules[*])
}

output "remote_port_forward" {
  description = "Remote Port Forward (bulk-rpf-rules) submodule output; null when not deployed."
  value       = one(module.rpf_rules[*])
}

output "sdp_static_ip_allocation" {
  description = "SDP Static IP Allocation (bulk-ssia-rules) submodule output; null when not deployed."
  value       = one(module.ssia_rules[*])
}

output "site_web_proxy" {
  description = "Site Web Proxy (bulk-swp-rules) submodule output; null when not deployed."
  value       = one(module.swp_rules[*])
}

output "socket_bypass" {
  description = "Socket Bypass (bulk-sb-rules) submodule output; null when not deployed."
  value       = one(module.sb_rules[*])
}

output "split_tunnel" {
  description = "Split Tunnel (bulk-st-rules) submodule output; null when not deployed."
  value       = one(module.st_rules[*])
}

output "terminal_server" {
  description = "Terminal Server (bulk-ts-rules) submodule output; null when not deployed."
  value       = one(module.ts_rules[*])
}

output "tls_inspection" {
  description = "TLS Inspection (bulk-tls-rules) submodule output; null when not deployed."
  value       = one(module.tls_rules[*])
}

output "wan_firewall" {
  description = "WAN Firewall (bulk-wf-rules) submodule output; null when not deployed."
  value       = one(module.wf_rules[*])
}

output "wan_network" {
  description = "WAN Network (bulk-wnw-rules) submodule output; null when not deployed."
  value       = one(module.wnw_rules[*])
}
