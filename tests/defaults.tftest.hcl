# Plan-time tests for the module. The azurerm provider is mocked, so no credentials, no
# features block, and no cloud calls are needed:
#   terraform init -backend=false && terraform test

mock_provider "azurerm" {}

variables {
  network_watcher_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/NetworkWatcherRG/providers/Microsoft.Network/networkWatchers/NetworkWatcher_uksouth"
  location           = "uksouth"

  flow_logs = {
    "fl-vnet-ldo-uks-tst-001" = {
      target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
      storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
    }
  }
}

run "creates_vnet_flow_log_with_defaults" {
  command = plan

  assert {
    condition     = azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].enabled == true && azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].version == 2
    error_message = "A flow log should default to enabled, format version 2."
  }

  assert {
    condition     = one(azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].retention_policy).enabled == true && one(azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].retention_policy).days == 90
    error_message = "Retention should default on for 90 days."
  }

  assert {
    condition     = length(azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].traffic_analytics) == 0
    error_message = "Without a workspace there should be no traffic_analytics block."
  }

  assert {
    condition     = azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].network_watcher_name == "NetworkWatcher_uksouth" && azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].resource_group_name == "NetworkWatcherRG"
    error_message = "The Network Watcher name and resource group should be parsed from network_watcher_id."
  }

  assert {
    condition     = azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].location == "uksouth"
    error_message = "location should reach the flow log."
  }

  assert {
    condition     = output.names == ["fl-vnet-ldo-uks-tst-001"] && output.blob_container_name == "insights-logs-flowlogflowevent"
    error_message = "names and blob_container_name outputs are wrong."
  }
}

# A workspace turns traffic analytics on, every 10 minutes, with the workspace region from location.
run "traffic_analytics_defaults" {
  command = plan

  variables {
    flow_logs = {
      "fl-vnet-ldo-uks-tst-001" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        traffic_analytics = {
          workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.OperationalInsights/workspaces/law-ldo-uks-tst-001"
          workspace_id          = "11111111-2222-3333-4444-555555555555"
        }
      }
    }
  }

  assert {
    condition     = one(azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].traffic_analytics).enabled == true
    error_message = "traffic_analytics should be enabled when a workspace is given."
  }

  assert {
    condition     = one(azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].traffic_analytics).interval_in_minutes == 10
    error_message = "traffic_analytics should default to a 10 minute interval."
  }

  assert {
    condition     = one(azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].traffic_analytics).workspace_region == "uksouth"
    error_message = "workspace_region should default to the module's location."
  }

  assert {
    condition     = one(azurerm_network_watcher_flow_log.this["fl-vnet-ldo-uks-tst-001"].traffic_analytics).workspace_id == "11111111-2222-3333-4444-555555555555"
    error_message = "workspace_id (the GUID) should reach the traffic_analytics block."
  }
}

# Subnet and NIC targets, every input overridden, and a disabled flow log whose traffic analytics
# follows it off.
run "subnet_and_nic_targets_with_overrides" {
  command = plan

  variables {
    location = null
    tags     = { environment = "tst" }
    flow_logs = {
      "fl-snet-ldo-uks-tst-001" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001/subnets/snet-app"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        version            = 5
        retention_policy   = { days = 30 }
        traffic_analytics = {
          workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.OperationalInsights/workspaces/law-ldo-uks-tst-001"
          workspace_id          = "11111111-2222-3333-4444-555555555555"
          workspace_region      = "ukwest"
          interval_in_minutes   = 60
        }
        timeouts = { create = "45m", delete = "45m" }
      }
      "fl-nic-ldo-uks-tst-001" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/networkInterfaces/nic-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        enabled            = false
        traffic_analytics = {
          workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.OperationalInsights/workspaces/law-ldo-uks-tst-001"
          workspace_id          = "11111111-2222-3333-4444-555555555555"
          workspace_region      = "uksouth"
        }
      }
    }
  }

  # A disabled flow log is a deliberate input here; the check only warns.
  expect_failures = [check.flow_logs_enabled]

  assert {
    condition     = azurerm_network_watcher_flow_log.this["fl-snet-ldo-uks-tst-001"].version == 5 && one(azurerm_network_watcher_flow_log.this["fl-snet-ldo-uks-tst-001"].retention_policy).days == 30
    error_message = "version and retention days should pass through."
  }

  assert {
    condition     = one(azurerm_network_watcher_flow_log.this["fl-snet-ldo-uks-tst-001"].traffic_analytics).workspace_region == "ukwest" && one(azurerm_network_watcher_flow_log.this["fl-snet-ldo-uks-tst-001"].traffic_analytics).interval_in_minutes == 60
    error_message = "workspace_region and interval_in_minutes should pass through."
  }

  assert {
    condition     = azurerm_network_watcher_flow_log.this["fl-nic-ldo-uks-tst-001"].enabled == false && one(azurerm_network_watcher_flow_log.this["fl-nic-ldo-uks-tst-001"].traffic_analytics).enabled == false
    error_message = "Traffic analytics should follow a disabled flow log off."
  }

  assert {
    condition     = azurerm_network_watcher_flow_log.this["fl-snet-ldo-uks-tst-001"].tags["environment"] == "tst"
    error_message = "tags should reach every flow log."
  }

  assert {
    condition     = azurerm_network_watcher_flow_log.this["fl-snet-ldo-uks-tst-001"].timeouts.create == "45m"
    error_message = "timeouts should pass through."
  }
}

run "rejects_nsg_target" {
  command = plan

  variables {
    flow_logs = {
      "fl-nsg" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/networkSecurityGroups/nsg-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
      }
    }
  }

  expect_failures = [var.flow_logs]
}

run "rejects_bad_network_watcher_id" {
  command = plan

  variables {
    network_watcher_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/NetworkWatcherRG"
  }

  expect_failures = [var.network_watcher_id]
}

run "rejects_bad_name" {
  command = plan

  variables {
    flow_logs = {
      "-bad-name-" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
      }
    }
  }

  expect_failures = [var.flow_logs]
}

run "rejects_workspace_resource_id_as_guid" {
  command = plan

  variables {
    flow_logs = {
      "fl-vnet-ldo-uks-tst-001" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        traffic_analytics = {
          workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.OperationalInsights/workspaces/law-ldo-uks-tst-001"
          workspace_id          = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.OperationalInsights/workspaces/law-ldo-uks-tst-001"
        }
      }
    }
  }

  expect_failures = [var.flow_logs]
}

run "rejects_traffic_analytics_on_disabled_flow_log" {
  command = plan

  variables {
    flow_logs = {
      "fl-vnet-ldo-uks-tst-001" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        enabled            = false
        traffic_analytics = {
          workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.OperationalInsights/workspaces/law-ldo-uks-tst-001"
          workspace_id          = "11111111-2222-3333-4444-555555555555"
          enabled               = true
        }
      }
    }
  }

  expect_failures = [var.flow_logs]
}

run "rejects_traffic_analytics_without_region" {
  command = plan

  variables {
    location = null
    flow_logs = {
      "fl-vnet-ldo-uks-tst-001" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        traffic_analytics = {
          workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.OperationalInsights/workspaces/law-ldo-uks-tst-001"
          workspace_id          = "11111111-2222-3333-4444-555555555555"
        }
      }
    }
  }

  expect_failures = [var.flow_logs]
}

run "rejects_bad_interval_and_version" {
  command = plan

  variables {
    flow_logs = {
      "fl-vnet-ldo-uks-tst-001" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        version            = 3
        traffic_analytics = {
          workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.OperationalInsights/workspaces/law-ldo-uks-tst-001"
          workspace_id          = "11111111-2222-3333-4444-555555555555"
          interval_in_minutes   = 30
        }
      }
    }
  }

  expect_failures = [var.flow_logs]
}

# Risky settings plan, with a warning.
run "warns_on_unbounded_retention_duplicate_target_and_version_1" {
  command = plan

  variables {
    flow_logs = {
      "fl-a" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        retention_policy   = { days = 0 }
        version            = 1
      }
      "fl-b" = {
        target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
        storage_account_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
      }
    }
  }

  expect_failures = [
    check.retention_bounded,
    check.one_flow_log_per_target,
    check.current_format_version,
  ]
}

run "warns_when_empty" {
  command = plan

  variables {
    flow_logs = {}
  }

  expect_failures = [check.has_flow_logs]
}
