output "blob_container_name" {
  description = "The blob container Network Watcher writes virtual network flow logs to, in each flow log's storage account. Azure creates it on the first write."
  value       = "insights-logs-flowlogflowevent"
}

output "flow_logs" {
  description = "Map of flow log name to { id, name, target_resource_id, storage_account_id, enabled, version, traffic_analytics_enabled }."
  value = { for k, fl in azurerm_network_watcher_flow_log.this : k => {
    id                        = fl.id
    name                      = fl.name
    target_resource_id        = fl.target_resource_id
    storage_account_id        = fl.storage_account_id
    enabled                   = fl.enabled
    version                   = fl.version
    traffic_analytics_enabled = try(fl.traffic_analytics[0].enabled, false)
  } }
}

output "ids" {
  description = "Map of flow log name to its resource id."
  value       = { for k, fl in azurerm_network_watcher_flow_log.this : k => fl.id }
}

output "names" {
  description = "The flow log names."
  value       = keys(azurerm_network_watcher_flow_log.this)
}

output "network_watcher_name" {
  description = "Name of the Network Watcher the flow logs belong to, parsed from network_watcher_id."
  value       = local.network_watcher_name
}

output "resource_group_name" {
  description = "Resource group of the Network Watcher, where the flow logs are created, parsed from network_watcher_id."
  value       = local.resource_group_name
}
