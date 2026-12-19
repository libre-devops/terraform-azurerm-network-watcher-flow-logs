output "flow_log_names" {
  description = "Names to check on the regional Network Watcher."
  value       = module.flow_logs.names
}

output "storage_account_name" {
  description = "The account holding the flow log blobs."
  value       = local.account
}
