terraform {
  required_providers {
    cato = {
      source  = "catonetworks/cato"
      version = ">= 2.1.0"
    }
  }
  required_version = ">= 1.7.0" # import/removed/moved blocks with for_each; map(string) null values
}
