# Virtual network flow logs keyed by name, on a virtual network, subnet or network interface, with
# optional traffic analytics into a Log Analytics workspace. Network security group flow logs can no
# longer be created, so this module refuses NSG targets. The Network Watcher is passed by id and its
# name and resource group parsed, so the flow logs land beside it (NetworkWatcherRG for the one Azure
# creates). Defaults: enabled, version 2, retention on for 90 days, and traffic analytics (when a
# workspace is given) every 10 minutes. Every argument and block of the resource in azurerm 5 is set
# from an input; none is left out.
#
# The resource is management plane only (Microsoft.Network), so Terraform needs no data-plane access to
# the storage account. Network Watcher itself writes the blobs.
resource "azurerm_network_watcher_flow_log" "this" {
  for_each = var.flow_logs

  name                 = each.key
  network_watcher_name = local.network_watcher_name
  resource_group_name  = local.resource_group_name
  location             = var.location
  tags                 = var.tags

  target_resource_id = each.value.target_resource_id
  storage_account_id = each.value.storage_account_id
  enabled            = each.value.enabled
  version            = each.value.version

  retention_policy {
    enabled = each.value.retention_policy.enabled
    days    = each.value.retention_policy.days
  }

  dynamic "traffic_analytics" {
    for_each = local.traffic_analytics[each.key] != null ? [local.traffic_analytics[each.key]] : []

    content {
      enabled               = traffic_analytics.value.enabled
      workspace_id          = traffic_analytics.value.workspace_id
      workspace_region      = traffic_analytics.value.workspace_region
      workspace_resource_id = traffic_analytics.value.workspace_resource_id
      interval_in_minutes   = traffic_analytics.value.interval_in_minutes
    }
  }

  timeouts {
    create = each.value.timeouts.create
    read   = each.value.timeouts.read
    update = each.value.timeouts.update
    delete = each.value.timeouts.delete
  }
}
