terraform {
  required_providers {
    cato = {
      source  = "catonetworks/cato"
      version = ">= 2.1.0"
    }
  }
  # >= 1.16.0: import blocks live INSIDE the bulk submodules (import_from_ids), which
  # requires import-blocks-in-child-modules (Terraform 1.16.0+). Also covers the earlier
  # need for import/removed/moved with for_each and map(string) null values (1.7+).
  required_version = ">= 1.16.0"
}
