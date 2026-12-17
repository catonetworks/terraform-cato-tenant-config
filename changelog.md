# Changelog

## 0.1.2 (2026-12-17)
- Updated documentation to include descriptions of various config types

### Featues
- Fixed updating the wf_rule module version number

## 0.1.1 (2026-12-16)

### Featues
- Fixed updating the wf_rule module version number
- Purged migration.tf

## 0.1.0 (2026-12-16)

### Features
- `import_all_from_ids` (bool, default `false`): one-switch WHOLE-TENANT brownfield adoption. When
  `true`, every Tier 0 dependency, every Tier 1 site (incl. the socket-site submodule tree), the native
  Private Access sections, and all 18 policy families are IMPORTED from their existing Cato ids (read
  from the export) instead of created. Bypasses the per-family `import_from_ids` map. Requires Terraform >= 1.16.0.
- `import_from_ids` (map(bool)): per-family brownfield adoption, keyed exactly by the `config_files`
  keys (`ifw_rules`, `wf_rules`, ...). Wired through to every bulk module. Ignored when `import_all_from_ids = true`.
- Added `3-import.tf`: embedded Tier 0/1 + sites import blocks (gated on `import_all_from_ids`), so
  whole-tenant adoption no longer needs a hand-written root `migration.tf`.

### Changes
- Policy families reached via the `config_dir` FALLBACK that decode to 0 rules now auto-skip (count = 0)
  instead of tripping their empty-policy guard, enabling "deploy one policy at a time". Explicitly-listed
  empty families still fire the guard.
- Consume the published bulk modules from the Terraform Registry (`catonetworks/bulk-*/cato`) instead of local paths.

## 0.0.1 (2026-12-15)
### Features
- Initial release. Packages the full Cato tenant build (account-level dependencies, sites, app connectors, private apps, groups, and the 18 bulk policy families) into a single module driven by a `config_data/` export.
- `config_dir` reads every default-named JSON present in a folder; `config_files` overrides individual types by path or disables a type with `null`.
- Missing config files never fail: absent types create no resources and their submodules are `count = 0`, so any subset (one, several, or all types) can be applied.
- Comprehensive outputs: name→id maps for every native resource plus the full output object of the socket-bulk-sites module and each of the 18 policy-family submodules, plus `config_present` / `config_paths` resolution diagnostics.

## 0.0.2 (2026-12-15)
### Features
- Incremented required provider version in the readme
