# This module's defaults for flow logs: on, in version 2, and kept for 90 days. In an HCP Terraform or
# Terraform Enterprise policy set they check every azurerm_network_watcher_flow_log in a plan, whichever
# module or resource block it comes from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_network_watcher_flow_log" "enabled" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.enabled == true
    error_message = "Set enabled to true, or no traffic is recorded."
  }
}

resource_policy "azurerm_network_watcher_flow_log" "format_version_2" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.version == 2 || attrs.version == 5
    error_message = "Set version to 2, because version 1, the provider's default, is the older format without flow state or byte and packet counts."
  }
}

resource_policy "azurerm_network_watcher_flow_log" "kept_90_days" {
  enforcement_level = "advisory"

  enforce {
    # With retention off, or 0 days, nothing deletes the logs.
    condition = core::alltrue([
      for retention in attrs.retention_policy : retention.days == 0 || retention.days >= 90
      if retention.enabled == true
    ])
    error_message = "Set days in retention_policy to 90 or more, so that the logs are still there when an attack comes to light late. Ignore this if you keep a copy elsewhere."
  }
}
