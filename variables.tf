variable "flow_logs" {
  description = <<-EOT
    Virtual network flow logs to create, keyed by flow log name (1 to 80 characters: letters, digits,
    '.', '-' and '_', starting with a letter or digit and ending with a letter, digit or '_').

    target_resource_id is the id of a virtual network, a subnet or a network interface. Network
    security group ids are refused: Azure no longer creates NSG flow logs, and retires the existing
    ones on 30 September 2027. Where flow logs overlap, Azure applies the most specific one:
    network interface, then subnet, then virtual network.

    storage_account_id is the account the flow log writes to (blob container
    insights-logs-flowlogflowevent). Learn requires a Standard (not Premium) account in the same region
    as the target, in a subscription of the same Microsoft Entra tenant. Retention days work only on
    general-purpose v2 accounts. Network Watcher keeps retention as a lifecycle management rule on the
    account, so do not manage a lifecycle (management) policy on the same account with Terraform: it
    would remove that rule.

    Secure and current defaults: enabled true; version 2 (the provider's default is the NSG-era 1;
    5 adds Private Link context but Learn lists it in a few regions only); retention on for 90 days
    (0 keeps the logs forever).

    traffic_analytics sends the processed flows to a Log Analytics workspace (table NTANetAnalytics).
    Give workspace_resource_id (the workspace's ARM id) and workspace_id (its workspace GUID, for
    example the log-analytics-workspace module's workspace_guids output). workspace_region defaults to
    the module's location. enabled defaults to the flow log's own enabled, since Azure refuses a
    disabled flow log with traffic analytics on. interval_in_minutes defaults to 10 (the provider's
    default is 60): rows arrive within minutes rather than up to an hour later, at a higher price per
    GB processed. Traffic analytics creates NWTA-prefixed data collection rule and endpoint resources in
    the workspace's resource group, outside Terraform's state.

    timeouts sets the flow log's create, read, update and delete timeouts (for example "45m"). Each key
    left unset uses the provider's default.
  EOT
  type = map(object({
    target_resource_id = string
    storage_account_id = string
    enabled            = optional(bool, true)
    version            = optional(number, 2)

    retention_policy = optional(object({
      enabled = optional(bool, true)
      days    = optional(number, 90)
    }), {})

    traffic_analytics = optional(object({
      workspace_resource_id = string
      workspace_id          = string
      workspace_region      = optional(string)
      enabled               = optional(bool)
      interval_in_minutes   = optional(number, 10)
    }))

    timeouts = optional(object({
      create = optional(string)
      read   = optional(string)
      update = optional(string)
      delete = optional(string)
    }), {})
  }))
  default = {}

  validation {
    condition     = alltrue([for k in keys(var.flow_logs) : can(regex("^[^\\W_]$|^[^\\W_][\\w.\\-]{0,78}\\w$", k))])
    error_message = "Each flow_logs key is the flow log name: 1 to 80 characters of letters, digits, '.', '-' and '_', starting with a letter or digit and ending with a letter, digit or '_'."
  }

  validation {
    condition = alltrue([
      for fl in values(var.flow_logs) : try(provider::azurerm::parse_resource_id(fl.target_resource_id).full_resource_type, "") != "Microsoft.Network/networkSecurityGroups"
    ])
    error_message = "A flow_logs target_resource_id is a network security group. Azure no longer creates NSG flow logs (they retire on 30 September 2027); target the virtual network, subnet or network interface instead."
  }

  validation {
    condition = alltrue([
      for fl in values(var.flow_logs) : contains([
        "Microsoft.Network/virtualNetworks",
        "Microsoft.Network/virtualNetworks/subnets",
        "Microsoft.Network/networkInterfaces",
      ], try(provider::azurerm::parse_resource_id(fl.target_resource_id).full_resource_type, ""))
    ])
    error_message = "Each flow_logs target_resource_id must be the id of a virtual network, a subnet or a network interface."
  }

  validation {
    condition     = alltrue([for fl in values(var.flow_logs) : try(provider::azurerm::parse_resource_id(fl.storage_account_id).full_resource_type, "") == "Microsoft.Storage/storageAccounts"])
    error_message = "Each flow_logs storage_account_id must be a storage account id (/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<name>)."
  }

  validation {
    condition     = alltrue([for fl in values(var.flow_logs) : contains([1, 2, 5], fl.version)])
    error_message = "Each flow_logs version must be 1, 2 or 5."
  }

  validation {
    condition     = alltrue([for fl in values(var.flow_logs) : fl.retention_policy.days >= 0 && floor(fl.retention_policy.days) == fl.retention_policy.days])
    error_message = "Each flow_logs retention_policy.days must be a whole number of days, 0 or more (0 keeps the logs forever)."
  }

  validation {
    condition = alltrue([
      for fl in values(var.flow_logs) : fl.traffic_analytics == null ? true : (
        try(provider::azurerm::parse_resource_id(fl.traffic_analytics.workspace_resource_id).full_resource_type, "") == "Microsoft.OperationalInsights/workspaces"
      )
    ])
    error_message = "Each traffic_analytics.workspace_resource_id must be a Log Analytics workspace id (/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.OperationalInsights/workspaces/<name>)."
  }

  validation {
    condition = alltrue([
      for fl in values(var.flow_logs) : fl.traffic_analytics == null ? true : can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", fl.traffic_analytics.workspace_id))
    ])
    error_message = "Each traffic_analytics.workspace_id must be the workspace's GUID (its customer id, such as the log-analytics-workspace module's workspace_guids output), not its resource id."
  }

  validation {
    condition = alltrue([
      for fl in values(var.flow_logs) : fl.traffic_analytics == null ? true : contains([10, 60], fl.traffic_analytics.interval_in_minutes)
    ])
    error_message = "Each traffic_analytics.interval_in_minutes must be 10 or 60."
  }

  validation {
    condition = alltrue([
      for fl in values(var.flow_logs) : fl.traffic_analytics == null ? true : !(fl.enabled == false && fl.traffic_analytics.enabled == true)
    ])
    error_message = "A flow log with enabled = false cannot have traffic_analytics.enabled = true: Azure requires traffic analytics to be off before (or with) the flow log being disabled. Leave traffic_analytics.enabled unset to follow the flow log."
  }

  validation {
    condition = alltrue([
      for fl in values(var.flow_logs) : fl.traffic_analytics == null ? true : (fl.traffic_analytics.workspace_region != null || var.location != null)
    ])
    error_message = "traffic_analytics needs the workspace's region: set traffic_analytics.workspace_region, or the module's location."
  }
}

variable "location" {
  description = "Azure region of the flow logs, which must be the Network Watcher's region. Leave null to let the provider read it from the Network Watcher. Also the default for traffic_analytics.workspace_region."
  type        = string
  default     = null
}

variable "network_watcher_id" {
  description = "Resource id of the regional Network Watcher the flow logs belong to. Azure creates NetworkWatcher_<region> in the NetworkWatcherRG resource group when the first virtual network in a region is created, unless the subscription opted out. The flow logs are created in that Network Watcher's resource group; its name and resource group are parsed from this id."
  type        = string

  validation {
    condition     = try(provider::azurerm::parse_resource_id(var.network_watcher_id).full_resource_type, "") == "Microsoft.Network/networkWatchers"
    error_message = "network_watcher_id must be a Network Watcher id of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Network/networkWatchers/<name>."
  }
}

variable "tags" {
  description = "Tags to apply to every flow log."
  type        = map(string)
  default     = {}
}
