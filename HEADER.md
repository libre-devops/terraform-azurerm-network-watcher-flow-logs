<div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Network Watcher flow logs

Record IP traffic for virtual networks, subnets and network interfaces in Azure Storage.
Enable traffic analytics per flow log to query the processed records in Log Analytics.

[![CI](https://github.com/libre-devops/terraform-azurerm-network-watcher-flow-logs/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-network-watcher-flow-logs/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-network-watcher-flow-logs?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-network-watcher-flow-logs/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

## Choosing a target

Pass the regional Network Watcher ID and a map of flow logs keyed by name. Each entry takes
a target resource ID and a storage account ID. Logs live in the watcher's resource group.
A network interface log takes precedence over a subnet log, which takes precedence over
a virtual network log. Avoid overlapping targets unless you want that behaviour.

Azure stopped accepting new NSG flow logs in June 2025. Existing NSG flow logs retire on
30 September 2027. The module rejects NSG IDs. [Microsoft's coverage list](https://learn.microsoft.com/azure/network-watcher/vnet-flow-logs-overview)
excludes App Service, Logic Apps and Functions. A quiet ASE subnet cannot establish that
outbound traffic is blocked.

## Example

```hcl
module "flow_logs" {
  source  = "libre-devops/network-watcher-flow-logs/azurerm"
  version = "~> 5.0"

  network_watcher_id = data.azurerm_network_watcher.this.id
  location           = local.location
  tags               = module.tags.tags

  flow_logs = {
    "fl-example" = {
      target_resource_id = module.network.vnet_id
      storage_account_id = module.storage.ids[local.account]
    }
  }
}
```

- [Minimal](examples/minimal) records one virtual network in a dedicated storage account.
- [Complete](examples/complete) adds a subnet log and traffic analytics.

## Storage, retention and cost

Use a Standard GPv2 account in the target region and the same Entra tenant. Network Watcher
writes to `insights-logs-flowlogflowevent`. It manages retention through the account's
lifecycle policy. Managing another lifecycle policy there can overwrite those rules.
The examples allow trusted services through the storage firewall and keep the account outside
an enforced perimeter. Check blob delivery with shared keys disabled before relying on this
configuration. The provider cannot assign a user-managed identity to the flow log.

Microsoft's [Network Watcher FAQ](https://learn.microsoft.com/azure/network-watcher/frequently-asked-questions)
sets three limits worth knowing before you choose the storage account and the workspace:

- A storage account behind a firewall has to allow trusted Azure services. Network Watcher
  tries the account key first and falls back to a token, which leaves 403 entries in the
  storage logs.
- Traffic analytics is not supported for a Log Analytics workspace in a network security
  perimeter: it cannot ingest into it. Use a workspace outside any perimeter, or leave
  `traffic_analytics` unset.
- Traffic analytics creates its own data collection endpoint and rule (`NWTA-*`) in the
  workspace's resource group, outside Terraform. Azure removes them with the flow log unless
  they are locked.

Each log defaults to enabled, version 2 and 90 days of retention. Zero days keeps the logs
indefinitely. Traffic analytics is optional and defaults to a ten minute interval when
configured. Choose 60 minutes for less frequent processing. Allow for [Network Watcher
charges](https://azure.microsoft.com/pricing/details/network-watcher/), storage and Log
Analytics ingestion. See [Microsoft's configuration guide](https://learn.microsoft.com/azure/network-watcher/vnet-flow-logs-manage)
for prerequisites and supported versions.

## Verification and cleanup

Check the flow log on the regional Network Watcher, then look for new blobs after generating
traffic on a supported target. With traffic analytics, query `NTANetAnalytics` after the
processing interval. Disable analytics when disabling the log. After destroy, check the watcher
resource group for remaining logs and the workspace group for Network Watcher analytics resources.

## Security scan exceptions

There are no module-specific HIGH or CRITICAL waivers.

## Reference
