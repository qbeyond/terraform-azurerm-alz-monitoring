locals {
  severity_by_level = { critical = 1, warning = 2, info = 3 }
  suffix_by_level   = { critical = "crit", warning = "warn", info = "info" }

  metric_scopes = {
    session_host_resource_groups = var.session_host_resource_group_ids
    storage_accounts             = var.storage_account_ids
    file_services                = [for id in var.storage_account_ids : "${id}/fileServices/default"]
  }

  # One Azure metric alert per rule, level and scope (resource group or storage account).
  metric_alerts = merge([
    for key, rule in local.selected_metric_rules : {
      for pair in setproduct(keys(rule.levels), local.metric_scopes[rule.scope]) :
      "${key}|${pair[0]}|${pair[1]}" => {
        rule      = rule
        level     = pair[0]
        threshold = rule.levels[pair[0]]
        scope     = pair[1]
        multi     = rule.scope == "session_host_resource_groups"
        # Resource group name or storage account name, makes the alert name unique per scope.
        scope_name = rule.scope == "file_services" ? split("/", pair[1])[8] : reverse(split("/", pair[1]))[0]
      }
    }
  ]...)
}

resource "azurerm_monitor_metric_alert" "this" {
  for_each            = local.metric_alerts
  name                = format("alr-%s-%s-%s-01-%s", var.environment, each.value.rule.name, local.suffix_by_level[each.value.level], each.value.scope_name)
  resource_group_name = var.log_analytics_workspace.resource_group_name
  description         = each.value.rule.description
  scopes              = [each.value.scope]
  severity            = local.severity_by_level[each.value.level]
  frequency           = each.value.rule.frequency
  window_size         = each.value.rule.window
  auto_mitigate       = true
  enabled             = var.alerts_enabled
  tags = merge(var.tags, {
    monitor_package = each.value.rule.monitor_package
    monitor_name    = each.value.rule.monitor_name
  })

  # Multi-resource alerts over a resource group need the resource type and the region.
  target_resource_type     = each.value.multi ? each.value.rule.target_resource_type : null
  target_resource_location = each.value.multi ? local.location : null

  criteria {
    metric_namespace = each.value.rule.metric_namespace
    metric_name      = each.value.rule.metric_name
    aggregation      = each.value.rule.aggregation
    operator         = each.value.rule.operator
    threshold        = each.value.threshold

    dynamic "dimension" {
      for_each = each.value.rule.dimensions
      content {
        name     = dimension.value.name
        operator = dimension.value.operator
        values   = dimension.value.values
      }
    }
  }

  dynamic "action" {
    for_each = toset(local.action_group_ids)
    content {
      action_group_id = action.value
      # Custom properties of the alert (team standard, variant 3). All values are strings.
      webhook_properties = {
        monitor_package        = each.value.rule.monitor_package
        severity               = tostring(local.severity_by_level[each.value.level])
        monitor_name           = each.value.rule.monitor_name
        monitor_description    = each.value.rule.description
        script_name            = "n/a"
        script_version         = "n/a"
        threshold              = tostring(each.value.threshold)
        value                  = "n/a"
        affected_entity        = each.value.rule.affected_entity
        additional_information = each.value.rule.additional_information
        event_rule_reference   = each.value.rule.event_rule_reference
        promote_to             = each.value.rule.promote_to
      }
    }
  }
}
