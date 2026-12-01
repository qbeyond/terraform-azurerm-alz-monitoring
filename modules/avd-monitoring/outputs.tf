output "log_alert_rules" {
  description = "Deployed log alert rules: key => resource ID."
  value       = { for key, rule in azurerm_monitor_scheduled_query_rules_alert_v2.this : key => rule.id }
}

output "metric_alert_rules" {
  description = "Deployed metric alert rules: rule|level|scope => resource ID."
  value       = { for key, rule in azurerm_monitor_metric_alert.this : key => rule.id }
}

output "runbooks" {
  description = "Deployed runbook names."
  value       = keys(azurerm_automation_runbook.this)
}

output "data_collection_rule_id" {
  description = "ID of the data collection rule for the session hosts, null when not created."
  value       = try(azurerm_monitor_data_collection_rule.session_hosts[0].id, null)
}
