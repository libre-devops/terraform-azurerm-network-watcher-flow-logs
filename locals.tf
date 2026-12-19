locals {
  network_watcher      = provider::azurerm::parse_resource_id(var.network_watcher_id)
  network_watcher_name = local.network_watcher.resource_name
  resource_group_name  = local.network_watcher.resource_group_name

  # The traffic_analytics block per flow log, resolved: enabled follows the flow log unless set, and
  # the workspace region falls back to the module's location. null means no block.
  traffic_analytics = {
    for name, fl in var.flow_logs : name => fl.traffic_analytics == null ? null : {
      enabled               = coalesce(fl.traffic_analytics.enabled, fl.enabled)
      workspace_id          = fl.traffic_analytics.workspace_id
      workspace_region      = coalesce(fl.traffic_analytics.workspace_region, var.location)
      workspace_resource_id = fl.traffic_analytics.workspace_resource_id
      interval_in_minutes   = fl.traffic_analytics.interval_in_minutes
    }
  }
}
