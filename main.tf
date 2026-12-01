data "azurerm_subscription" "current" {}

resource "azurerm_monitor_action_group" "eventpipeline" {
  count               = var.event_pipeline_config.enabled ? 1 : 0
  name                = "EventPipelineCentral_AG_1"
  resource_group_name = var.log_analytics_workspace.resource_group_name
  short_name          = "monitorhook"
  tags                = var.tags

  webhook_receiver {
    name                    = var.event_pipeline_config.name
    service_uri             = replace(var.event_pipeline_config.service_uri, "{{secret}}", var.secret)
    use_common_alert_schema = true
  }
}

resource "azurerm_monitor_action_group" "optional" {
  count               = (var.event_pipeline_config.enabled && anytrue([for k, v in local.all_alertrules : lookup(v, "non_productive", false)]) && var.event_pipeline_config.service_uri_integration != "") ? 1 : 0
  name                = "EventPipelineCentral_AG_2"
  resource_group_name = var.log_analytics_workspace.resource_group_name
  short_name          = "monitorhook"
  tags                = var.tags

  webhook_receiver {
    name                    = var.event_pipeline_config.name
    service_uri             = replace(var.event_pipeline_config.service_uri_integration, "{{secret}}", var.secret_integration)
    use_common_alert_schema = true
  }
}

resource "azurerm_monitor_action_group" "forwarder" {
  name                = "EventPipelineForwarder_AG_1"
  resource_group_name = var.log_analytics_workspace.resource_group_name
  short_name          = "agepfwd"
  tags                = var.tags

  webhook_receiver {
    name                    = "whepfwd"
    service_uri             = replace(var.event_pipeline_config.service_uri_forwarder, "{{secret}}", var.secret_forwarder)
    use_common_alert_schema = true
  }
}

resource "azurerm_monitor_action_group" "forwarder_2" {
  name                = "EventPipelineForwarder_AG_2"
  resource_group_name = var.log_analytics_workspace.resource_group_name
  short_name          = "agepfwd2"
  tags                = var.tags

  webhook_receiver {
    name                    = "whepfwd2"
    service_uri             = replace(var.event_pipeline_config.service_uri_forwarder_2, "{{secret}}", var.secret_forwarder_2)
    use_common_alert_schema = true
  }
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "this" {
  for_each            = local.all_alertrules
  name                = each.key
  display_name        = lookup(each.value, "display_name", null)
  location            = var.log_analytics_workspace.location
  resource_group_name = var.log_analytics_workspace.resource_group_name
  tags                = var.tags

  scopes                    = [var.log_analytics_workspace.id]
  description               = each.value.description
  enabled                   = lookup(each.value, "enabled", true)
  severity                  = lookup(each.value, "severity", 0)
  skip_query_validation     = lookup(each.value, "skip_query_validation", true)
  evaluation_frequency      = each.value.frequency
  window_duration           = each.value.time_window
  query_time_range_override = lookup(each.value, "query_time_range_override", null)

  # Uses the forwarder action group only for "alr-prd-AzureHeartbeat-law-logsea-warn-01"; 
  # all other rules use either the optional or eventpipeline action group depending on the non_productive flag.
  action {
    action_groups = (
      each.key == "alr-prd-AzureHeartbeat-law-logsea-warn-01" ?
      [azurerm_monitor_action_group.forwarder.id] :
      (
        lookup(each.value, "non_productive", false) ?
        azurerm_monitor_action_group.optional[*].id :
        azurerm_monitor_action_group.eventpipeline[*].id
      )
    )
  }

  criteria {
    query = templatefile(each.value.query_path, {
      "tenant"     = local.customer_code
      "all_events" = local.selected_events
    })
    time_aggregation_method = "Count"
    operator                = "GreaterThan"
    threshold               = 0

    dimension {
      name     = "RawData"
      operator = "Include"
      values   = ["*"]
    }

    dynamic "failing_periods" {
      for_each = try(each.value.include_failing_periods, null) != null ? [each.value.include_failing_periods] : []
      content {
        minimum_failing_periods_to_trigger_alert = failing_periods.value.minimum_failing_periods_to_trigger_alert
        number_of_evaluation_periods             = failing_periods.value.number_of_evaluation_periods
      }
    }

    resource_id_column = "_ResourceId"
  }

  dynamic "identity" {
    for_each = try(each.value.identity, null) != null ? [each.value.identity] : []
    content {
      type         = identity.value.type
      identity_ids = lower(identity.value.type) == "userassigned" ? try(identity.value.identity_ids, []) : null
    }
  }

  target_resource_types = lookup(each.value, "target_resource_types", [
    "microsoft.compute/virtualmachines",
    "microsoft.hybridcompute/machines",
    "microsoft.compute/virtualmachinescalesets"
  ])

  depends_on = [
    azurerm_role_assignment.this
  ]
}

resource "azurerm_monitor_data_collection_endpoint" "dce" {
  name                = "dce-prd-${var.log_analytics_workspace.location}-lawEndpoint-01"
  resource_group_name = var.log_analytics_workspace.resource_group_name
  location            = var.log_analytics_workspace.location
  tags                = var.tags
}

resource "azurerm_monitor_data_collection_endpoint" "additional_dces" {
  for_each            = var.additional_regions
  name                = "dce-prd-${each.value}-endpoint-01"
  resource_group_name = var.log_analytics_workspace.resource_group_name
  location            = each.value
  tags                = var.tags
}

data "azurerm_logic_app_workflow" "eventparser" {
  count               = var.event_parser_deployment == true ? 1 : 0
  name                = "logic-${local.customer_code}-prd-eventparser"
  resource_group_name = var.log_analytics_workspace.resource_group_name
  depends_on          = [azurerm_resource_group_template_deployment.this]
}

resource "azurerm_monitor_action_group" "eventparser" {
  count               = var.event_parser_deployment == true ? 1 : 0
  name                = "ag-${local.customer_code}-prd-eventparser"
  resource_group_name = var.log_analytics_workspace.resource_group_name
  short_name          = "agprdparser"

  logic_app_receiver {
    name                    = "QBY EventParser"
    resource_id             = data.azurerm_logic_app_workflow.eventparser[0].id
    callback_url            = data.azurerm_logic_app_workflow.eventparser[0].access_endpoint
    use_common_alert_schema = true
  }
  lifecycle {
    ignore_changes = [logic_app_receiver]
  }
  tags = var.tags
}

resource "azurerm_user_assigned_identity" "this" {
  name                = "uami-tenantreader"
  location            = var.log_analytics_workspace.location
  resource_group_name = var.log_analytics_workspace.resource_group_name
  tags                = var.tags
}

resource "azurerm_role_assignment" "this" {
  scope                = "/providers/Microsoft.Management/managementGroups/${var.management_group_id}"
  role_definition_name = "Reader"
  principal_id         = azurerm_user_assigned_identity.this.principal_id
}

#------------------------------------------ Dalli Implementation -----------------------------------
# Example call for the QBY AVD pilot. Copy this block into the root module of the target repository, next to the
# existing module call of terraform-azurerm-alz-monitoring, and replace the <...> values.

module "avd_monitoring" {
  source = "./modules/avd-monitoring"

  # Same workspace object as for the alz-monitoring module. Only id, name, resource_group_name and location are used.
  /* log_analytics_workspace = {
    id                  = var.log_analytics_workspace.id
    name                = var.log_analytics_workspace.name
    resource_group_name = var.log_analytics_workspace.resource_group_name
    location            = var.log_analytics_workspace.location
  } */

  log_analytics_workspace = var.log_analytics_workspace

  # Created by the alz-monitoring module in the workspace resource group. Open point: which of the two forwarders
  # is the right target for the pilot (see README).
  action_group_names = var.avd_monitoring_config.action_groups

  # Pilot: deploy everything disabled first, check in the portal, then set to true.
  alerts_enabled = false

  create_job_streams_diagnostic_setting = false

  packages = {
    host_pool    = true
    fslogix      = true
    session_host = true
    storage      = true
  }
  optional_rules = []

  host_pool_subscription_id       = var.avd_monitoring_config.subscription_id
  host_pool_resource_group_names  = var.avd_monitoring_config.resource_group_names
  session_host_resource_group_ids = var.avd_monitoring_config.resource_group_ids
  storage_account_ids             = var.avd_monitoring_config.storage_account_ids

  automation_account = {
    id                  = var.aac_management.id
    name                = var.aac_management.name
    resource_group_name = var.aac_management.resource_group_name
  }

  data_collection = {
    enabled = false # true when the FSLogix events and the disk counter are not collected yet
  }
}
