# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated. They are the place to enforce module-wide consistency.

# The module does nothing without at least one flow log.
check "has_flow_logs" {
  assert {
    condition     = length(var.flow_logs) > 0
    error_message = "No flow_logs were supplied, so this module creates nothing."
  }
}

# A disabled flow log records nothing.
check "flow_logs_enabled" {
  assert {
    condition     = alltrue([for fl in values(var.flow_logs) : fl.enabled])
    error_message = "A flow log has enabled = false, so no traffic is recorded for its target."
  }
}

# Retention off, or 0 days, keeps every blob forever, so storage cost grows without limit.
check "retention_bounded" {
  assert {
    condition     = alltrue([for fl in values(var.flow_logs) : fl.retention_policy.enabled && fl.retention_policy.days > 0])
    error_message = "A flow log keeps its logs forever (retention_policy disabled or days = 0). Set a number of days, or manage a lifecycle rule on the account by hand."
  }
}

# Two flow logs on the same target record the same traffic twice at best; Azure applies one flow log
# per target. Overlap between levels (a VNet and one of its subnets) is allowed: the most specific wins.
check "one_flow_log_per_target" {
  assert {
    condition     = length(distinct([for fl in values(var.flow_logs) : lower(fl.target_resource_id)])) == length(var.flow_logs)
    error_message = "Two flow_logs entries have the same target_resource_id. Use one flow log per virtual network, subnet or network interface."
  }
}

# Version 1 is the NSG-era format without flow state or byte and packet counts.
check "current_format_version" {
  assert {
    condition     = alltrue([for fl in values(var.flow_logs) : fl.version != 1])
    error_message = "A flow log uses format version 1, which has no flow state or byte and packet counts. Version 2 is current for virtual network flow logs."
  }
}
