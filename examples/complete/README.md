<div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete flow log example

A subnet log takes priority over the VNet log for the workloads subnet. It sends traffic analytics to Log Analytics every ten minutes. Check the NTANetAnalytics table after generating traffic.

The example looks up NetworkWatcher_&lt;region&gt; in NetworkWatcherRG after creating the
network. If automatic creation is disabled, supply an existing regional watcher. The
watcher itself stays in place when the stack is destroyed. Verify the flow logs are gone
from its resource group afterwards. Storage and monitoring charges apply.

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
locals {
  location = var.regions[var.loc]
  suffix   = "${var.short}-${var.loc}-${terraform.workspace}-fl02"
  rg_name  = "rg-${local.suffix}"
  account  = "st${var.short}${var.loc}${terraform.workspace}fl02"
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

module "workspace" {
  source                   = "libre-devops/log-analytics-workspace/azurerm"
  version                  = "~> 5.3"
  resource_group_id        = module.rg.ids[local.rg_name]
  location                 = local.location
  tags                     = module.tags.tags
  log_analytics_workspaces = { ("law-${local.suffix}") = {} }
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
    "fl-subnet-${local.suffix}" = {
      target_resource_id = module.network.subnet_ids["workloads"]
      storage_account_id = module.storage.ids[local.account]
      traffic_analytics = {
        workspace_resource_id = module.workspace.workspace_ids["law-${local.suffix}"]
        workspace_id          = module.workspace.workspace_guids["law-${local.suffix}"]
      }
    }
  }
}
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 5.0.0, < 6.0.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_flow_logs"></a> [flow\_logs](#module\_flow\_logs) | ../../ | n/a |
| <a name="module_network"></a> [network](#module\_network) | libre-devops/network/azurerm | ~> 5.1 |
| <a name="module_rg"></a> [rg](#module\_rg) | libre-devops/rg/azurerm | ~> 5.0 |
| <a name="module_storage"></a> [storage](#module\_storage) | libre-devops/storage-account/azurerm | ~> 5.2 |
| <a name="module_tags"></a> [tags](#module\_tags) | libre-devops/tags/azurerm | ~> 4.0 |
| <a name="module_workspace"></a> [workspace](#module\_workspace) | libre-devops/log-analytics-workspace/azurerm | ~> 5.3 |

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_network_watcher.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/network_watcher) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_loc"></a> [loc](#input\_loc) | Short Azure region code used in resource names (for example uks). | `string` | `"uks"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eus": "eastus",<br/>  "euw": "westeurope",<br/>  "uks": "uksouth",<br/>  "ukw": "ukwest"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_flow_log_names"></a> [flow\_log\_names](#output\_flow\_log\_names) | Names to check on the regional Network Watcher. |
| <a name="output_storage_account_name"></a> [storage\_account\_name](#output\_storage\_account\_name) | The account holding the flow log blobs. |
<!-- END_TF_DOCS -->
