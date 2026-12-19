locals {
  location = var.regions[var.loc]
  suffix   = "${var.short}-${var.loc}-${terraform.workspace}-fl01"
  rg_name  = "rg-${local.suffix}"
  account  = "st${var.short}${var.loc}${terraform.workspace}fl01"
}

module "tags" {
  source          = "libre-devops/tags/azurerm"
  version         = "~> 4.0"
  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = "main"
  deployed_repo   = "terraform-azurerm-network-watcher-flow-logs"
}

module "rg" {
  source          = "libre-devops/rg/azurerm"
  version         = "~> 5.0"
  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

module "network" {
  source            = "libre-devops/network/azurerm"
  version           = "~> 5.1"
  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags
  vnet_name         = "vnet-${local.suffix}"
  address_space     = ["10.48.0.0/16"]
  subnets = {
    workloads = { address_prefixes = ["10.48.1.0/24"] }
  }
}

data "azurerm_network_watcher" "this" {
  name                = "NetworkWatcher_${local.location}"
  resource_group_name = "NetworkWatcherRG"
  depends_on          = [module.network]
}

module "storage" {
  source            = "libre-devops/storage-account/azurerm"
  version           = "~> 5.2"
  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  storage_accounts = {
    (local.account) = {
      public_network_access_enabled = false
      network_rules                 = { default_action = "Deny", bypass = ["AzureServices"] }
    }
  }
}

module "flow_logs" {
  source             = "../../"
  network_watcher_id = data.azurerm_network_watcher.this.id
  location           = local.location
  tags               = module.tags.tags

  flow_logs = {
    "fl-vnet-${local.suffix}" = {
      target_resource_id = module.network.vnet_id
      storage_account_id = module.storage.ids[local.account]
    }
  }
}
