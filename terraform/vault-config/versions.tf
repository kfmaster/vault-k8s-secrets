terraform {
  required_version = ">= 1.6"
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = ">= 4.4"
    }
  }
}

# Auth to Vault comes from VAULT_ADDR / VAULT_TOKEN (or JWT in CI), never hard-coded.
provider "vault" {}
