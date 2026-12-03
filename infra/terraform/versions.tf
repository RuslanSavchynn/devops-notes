terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
      # Latest release at time of writing: 5.15.0 (2026-11-24, registry.terraform.io).
      version = "~> 5.15"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  features {}
  # Uses credentials from `az login`. Set ARM_SUBSCRIPTION_ID or var.subscription_id.
  subscription_id = var.subscription_id
}
