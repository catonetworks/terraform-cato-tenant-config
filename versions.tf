terraform {
  required_providers {
    cato = {
      source  = "catonetworks/cato"
      version = ">= 2.0.1"
    }
  }
  required_version = ">= 1.7.0" # import/removed/moved blocks with for_each; map(string) null values
}
