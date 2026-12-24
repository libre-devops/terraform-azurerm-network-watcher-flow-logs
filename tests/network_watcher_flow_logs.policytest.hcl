policytest {
  targets = ["network_watcher_flow_logs.policy.hcl"]
}

# What the module builds when only the required inputs are given.
resource "azurerm_network_watcher_flow_log" "module_defaults" {
  attrs = {
    enabled          = true
    version          = 2
    retention_policy = [{ enabled = true, days = 90 }]
  }
}

resource "azurerm_network_watcher_flow_log" "version_5" {
  attrs = {
    enabled          = true
    version          = 5
    retention_policy = [{ enabled = true, days = 90 }]
  }
}

# 0 days keeps the logs for good.
resource "azurerm_network_watcher_flow_log" "zero_days" {
  attrs = {
    enabled          = true
    version          = 2
    retention_policy = [{ enabled = true, days = 0 }]
  }
}

# So does no retention at all.
resource "azurerm_network_watcher_flow_log" "retention_off" {
  attrs = {
    enabled          = true
    version          = 2
    retention_policy = [{ enabled = false, days = 7 }]
  }
}

resource "azurerm_network_watcher_flow_log" "switched_off" {
  expect_failure = true
  attrs = {
    enabled          = false
    version          = 2
    retention_policy = [{ enabled = true, days = 90 }]
  }
}

resource "azurerm_network_watcher_flow_log" "version_1" {
  expect_failure = true
  attrs = {
    enabled          = true
    version          = 1
    retention_policy = [{ enabled = true, days = 90 }]
  }
}

resource "azurerm_network_watcher_flow_log" "version_left_out" {
  expect_failure = true
  attrs = {
    enabled          = true
    version          = null
    retention_policy = [{ enabled = true, days = 90 }]
  }
}

resource "azurerm_network_watcher_flow_log" "kept_89_days" {
  expect_failure = true
  attrs = {
    enabled          = true
    version          = 2
    retention_policy = [{ enabled = true, days = 89 }]
  }
}
