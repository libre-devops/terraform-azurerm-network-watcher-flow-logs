<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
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

# Terraform Azure Network Watcher Flow Logs

Virtual network flow logs on a regional Network Watcher: IP traffic for virtual networks, subnets and network interfaces recorded in Azure Storage, with optional traffic analytics.

[![CI](https://github.com/libre-devops/terraform-azurerm-network-watcher-flow-logs/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-network-watcher-flow-logs/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-network-watcher-flow-logs?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-network-watcher-flow-logs/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-network-watcher-flow-logs)](./LICENSE)

---

## Overview

Flow logs keyed by name on one regional Network Watcher. Each entry takes a target resource ID (a
virtual network, a subnet or a network interface) and a storage account ID, and the logs live in
the watcher's resource group. A log defaults to **enabled**, **version 2** and **90 days** of
retention; **traffic analytics** is optional per log.

A network interface log takes precedence over a subnet log, which takes precedence over a virtual
network log. Avoid overlapping targets unless you want that behaviour.

Azure stopped accepting new NSG flow logs in June 2025, and existing NSG flow logs retire on
30 September 2027, so the module rejects NSG IDs.
[Microsoft's coverage list](https://learn.microsoft.com/azure/network-watcher/vnet-flow-logs-overview)
excludes App Service, Logic Apps and Functions: an empty log for a subnet that hosts them does not
show that its traffic is blocked.

## Usage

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

## Examples

- [`examples/minimal`](./examples/minimal) - one virtual network recorded in a dedicated storage
  account.
- [`examples/complete`](./examples/complete) - adds a subnet log and traffic analytics.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `enabled` | `azurerm_network_watcher_flow_log` | Set enabled to true, or no traffic is recorded. |
| `format_version_2` | `azurerm_network_watcher_flow_log` | Set version to 2, because version 1, the provider's default, is the older format without flow state or byte and packet counts. |
| `kept_90_days` | `azurerm_network_watcher_flow_log` | Set days in `retention_policy` to 90 or more, so that the logs are still there when an attack comes to light late. Ignore this if you keep a copy elsewhere. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just plan`, `just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform
policies and their tests; needs tfpolicy), and `just docs` (the plan/apply/destroy recipes mirror
the action; `just e2e` applies an example then always destroys it, defaulting to `minimal`, so
nothing is left running). Releasing is also `just`: `just increment-release [patch|minor|major]`
bumps, tags, and publishes a GitHub release, and the Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. This module has no waivers.

## Reference

<!-- BEGIN_TF_DOCS -->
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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_network_watcher_flow_log.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/network_watcher_flow_log) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_flow_logs"></a> [flow\_logs](#input\_flow\_logs) | Virtual network flow logs to create, keyed by flow log name (1 to 80 characters: letters, digits,<br/>'.', '-' and '\_', starting with a letter or digit and ending with a letter, digit or '\_').<br/><br/>target\_resource\_id is the id of a virtual network, a subnet or a network interface. Network<br/>security group ids are refused: Azure no longer creates NSG flow logs, and retires the existing<br/>ones on 30 September 2027. Where flow logs overlap, Azure applies the most specific one:<br/>network interface, then subnet, then virtual network.<br/><br/>storage\_account\_id is the account the flow log writes to (blob container<br/>insights-logs-flowlogflowevent). Learn requires a Standard (not Premium) account in the same region<br/>as the target, in a subscription of the same Microsoft Entra tenant. Retention days work only on<br/>general-purpose v2 accounts. Network Watcher keeps retention as a lifecycle management rule on the<br/>account, so do not manage a lifecycle (management) policy on the same account with Terraform: it<br/>would remove that rule.<br/><br/>Secure and current defaults: enabled true; version 2 (the provider's default is the NSG-era 1;<br/>5 adds Private Link context but Learn lists it in a few regions only); retention on for 90 days<br/>(0 keeps the logs forever).<br/><br/>traffic\_analytics sends the processed flows to a Log Analytics workspace (table NTANetAnalytics).<br/>Give workspace\_resource\_id (the workspace's ARM id) and workspace\_id (its workspace GUID, for<br/>example the log-analytics-workspace module's workspace\_guids output). workspace\_region defaults to<br/>the module's location. enabled defaults to the flow log's own enabled, since Azure refuses a<br/>disabled flow log with traffic analytics on. interval\_in\_minutes defaults to 10 (the provider's<br/>default is 60): rows arrive within minutes rather than up to an hour later, at a higher price per<br/>GB processed. Traffic analytics creates NWTA-prefixed data collection rule and endpoint resources in<br/>the workspace's resource group, outside Terraform's state.<br/><br/>timeouts sets the flow log's create, read, update and delete timeouts (for example "45m"). Each key<br/>left unset uses the provider's default. | <pre>map(object({<br/>    target_resource_id = string<br/>    storage_account_id = string<br/>    enabled            = optional(bool, true)<br/>    version            = optional(number, 2)<br/><br/>    retention_policy = optional(object({<br/>      enabled = optional(bool, true)<br/>      days    = optional(number, 90)<br/>    }), {})<br/><br/>    traffic_analytics = optional(object({<br/>      workspace_resource_id = string<br/>      workspace_id          = string<br/>      workspace_region      = optional(string)<br/>      enabled               = optional(bool)<br/>      interval_in_minutes   = optional(number, 10)<br/>    }))<br/><br/>    timeouts = optional(object({<br/>      create = optional(string)<br/>      read   = optional(string)<br/>      update = optional(string)<br/>      delete = optional(string)<br/>    }), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_location"></a> [location](#input\_location) | Azure region of the flow logs, which must be the Network Watcher's region. Leave null to let the provider read it from the Network Watcher. Also the default for traffic\_analytics.workspace\_region. | `string` | `null` | no |
| <a name="input_network_watcher_id"></a> [network\_watcher\_id](#input\_network\_watcher\_id) | Resource id of the regional Network Watcher the flow logs belong to. Azure creates NetworkWatcher\_<region> in the NetworkWatcherRG resource group when the first virtual network in a region is created, unless the subscription opted out. The flow logs are created in that Network Watcher's resource group; its name and resource group are parsed from this id. | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags to apply to every flow log. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_blob_container_name"></a> [blob\_container\_name](#output\_blob\_container\_name) | The blob container Network Watcher writes virtual network flow logs to, in each flow log's storage account. Azure creates it on the first write. |
| <a name="output_flow_logs"></a> [flow\_logs](#output\_flow\_logs) | Map of flow log name to { id, name, target\_resource\_id, storage\_account\_id, enabled, version, traffic\_analytics\_enabled }. |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of flow log name to its resource id. |
| <a name="output_names"></a> [names](#output\_names) | The flow log names. |
| <a name="output_network_watcher_name"></a> [network\_watcher\_name](#output\_network\_watcher\_name) | Name of the Network Watcher the flow logs belong to, parsed from network\_watcher\_id. |
| <a name="output_resource_group_name"></a> [resource\_group\_name](#output\_resource\_group\_name) | Resource group of the Network Watcher, where the flow logs are created, parsed from network\_watcher\_id. |
<!-- END_TF_DOCS -->
