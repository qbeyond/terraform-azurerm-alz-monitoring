locals {
  location = coalesce(var.location, var.log_analytics_workspace.location)

  # Standard rules of an enabled part are always deployed, optional rules only when listed.
  selected = {
    for key, rule in merge(local.log_rules, local.metric_rules) : key => true
    if var.packages[rule.package]
    && !contains(var.disabled_rules, key)
    && (rule.tier == "standard" || contains(var.optional_rules, key))
  }

  selected_log_rules    = { for key, rule in local.log_rules : key => rule if lookup(local.selected, key, false) }
  selected_metric_rules = { for key, rule in local.metric_rules : key => rule if lookup(local.selected, key, false) }

  action_group_ids = [for ag in data.azurerm_monitor_action_group.this : ag.id]
}

data "azurerm_monitor_action_group" "this" {
  for_each            = toset(var.action_group_names)
  name                = each.value
  resource_group_name = coalesce(var.action_group_resource_group_name, var.log_analytics_workspace.resource_group_name)
}

# Log alert rules, built like terraform-azurerm-alz-monitoring: the query returns _ResourceId and RawData
# (team standard, variant 2) and every RawData value becomes its own alert through the dimension.
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "this" {
  for_each            = local.selected_log_rules
  name                = format("alr-%s-%s-01", var.environment, each.value.name)
  location            = var.log_analytics_workspace.location
  resource_group_name = var.log_analytics_workspace.resource_group_name
  tags = merge(var.tags, {
    monitor_package = "AZ_AVD"
    monitor_name    = each.value.monitor_name
  })

  scopes                = [var.log_analytics_workspace.id]
  description           = each.value.description
  enabled               = var.alerts_enabled
  severity              = each.value.severity
  skip_query_validation = true
  evaluation_frequency  = each.value.frequency
  window_duration       = each.value.time_window

  action {
    action_groups = local.action_group_ids
  }

  criteria {
    query                   = file(each.value.query_path)
    time_aggregation_method = "Count"
    operator                = "GreaterThan"
    threshold               = 0

    dimension {
      name     = "RawData"
      operator = "Include"
      values   = ["*"]
    }

    resource_id_column = "_ResourceId"
  }
}
