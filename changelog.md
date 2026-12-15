# Changelog

## 0.0.1 (2026-12-15)
### Features
- Initial release. Packages the full Cato tenant build (account-level dependencies, sites, app connectors, private apps, groups, and the 18 bulk policy families) into a single module driven by a `config_data/` export.
- `config_dir` reads every default-named JSON present in a folder; `config_files` overrides individual types by path or disables a type with `null`.
- Missing config files never fail: absent types create no resources and their submodules are `count = 0`, so any subset (one, several, or all types) can be applied.
- Comprehensive outputs: name→id maps for every native resource plus the full output object of the socket-bulk-sites module and each of the 18 policy-family submodules, plus `config_present` / `config_paths` resolution diagnostics.

## 0.0.2 (2026-12-15)
### Features
- Incremented required provider version in the readme