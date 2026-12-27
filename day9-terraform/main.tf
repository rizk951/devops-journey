terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "lab" {
  name     = "rg-devops-${var.env}"
  location = var.location

  tags = {
    owner = "rizk"
    env   = var.env
  }
}
