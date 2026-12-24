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
