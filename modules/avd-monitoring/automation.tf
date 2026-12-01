locals {
  # Runbooks of the enabled parts. Without an automation account nothing is deployed (see the check below).
  selected_runbooks = {
    for name, rb in local.runbooks : name => rb
    if var.packages[rb.package] && var.automation_account != null
  }

  # azurerm requires lowercase parameter names in job schedules.
  runbook_parameters = {
    UdAvdHostPoolLogData = {
      subscriptionid     = coalesce(var.host_pool_subscription_id, "missing")
      resourcegroupnames = join(",", var.host_pool_resource_group_names)
    }
    UdAvdStorageLogData = {
      storageaccountids = join(",", var.storage_account_ids)
    }
  }

  # Automation schedules run at most hourly, so a 5-minute interval needs 12 hourly schedules with offsets.
  runbook_schedules = merge([
    for name, rb in local.selected_runbooks : {
      for i in range(60 / rb.interval_minutes) :
      "${name}-${i}" => { runbook = name, offset_minutes = i * rb.interval_minutes }
    }
  ]...)
}

check "automation_account_for_runbook_rules" {
  assert {
    condition     = var.automation_account != null || !(var.packages.host_pool || var.packages.storage)
    error_message = "host_pool or storage is enabled without automation_account: the runbooks are not deployed and the load and free share rules stay silent."
  }
}

resource "time_static" "schedule_base" {
  count = length(local.selected_runbooks) > 0 ? 1 : 0
}

resource "azurerm_automation_runbook" "this" {
  for_each                = local.selected_runbooks
  name                    = each.key
  location                = coalesce(var.automation_account.location, local.location)
  resource_group_name     = var.automation_account.resource_group_name
  automation_account_name = var.automation_account.name
  runbook_type            = each.value.runbook_type
  description             = each.value.description
  log_progress            = false
  log_verbose             = false
  content                 = file(each.value.script_path)
  tags                    = var.tags
}

resource "azurerm_automation_schedule" "this" {
  for_each                = local.runbook_schedules
  name                    = "sch-${each.key}"
  resource_group_name     = var.automation_account.resource_group_name
  automation_account_name = var.automation_account.name
  frequency               = "Hour"
  interval                = 1
  timezone                = "Etc/UTC"
  start_time              = timeadd(time_static.schedule_base[0].rfc3339, format("%dm", 15 + each.value.offset_minutes))

  lifecycle {
    ignore_changes = [start_time]
  }
}

resource "azurerm_automation_job_schedule" "this" {
  for_each                = local.runbook_schedules
  resource_group_name     = var.automation_account.resource_group_name
  automation_account_name = var.automation_account.name
  schedule_name           = azurerm_automation_schedule.this[each.key].name
  runbook_name            = azurerm_automation_runbook.this[each.value.runbook].name
  parameters              = local.runbook_parameters[each.value.runbook]
}

# The runbook-based rules read the job output from AzureDiagnostics (Category JobStreams).
resource "azurerm_monitor_diagnostic_setting" "job_streams" {
  count                      = var.create_job_streams_diagnostic_setting && length(local.selected_runbooks) > 0 ? 1 : 0
  name                       = "diag-avd-monitoring-jobstreams"
  target_resource_id         = var.automation_account.id
  log_analytics_workspace_id = var.log_analytics_workspace.id

  enabled_log {
    category = "JobStreams"
  }
}

# Reader for the automation account identity on what the runbooks read.
locals {
  reader_scopes = var.create_role_assignments && var.automation_account != null ? merge(
    lookup(local.selected_runbooks, "UdAvdHostPoolLogData", null) == null ? {} : {
      for rg in var.host_pool_resource_group_names : "hostpool-${rg}" => "/subscriptions/${var.host_pool_subscription_id}/resourceGroups/${rg}"
    },
    lookup(local.selected_runbooks, "UdAvdStorageLogData", null) == null ? {} : {
      for id in var.storage_account_ids : "storage-${reverse(split("/", id))[0]}" => id
    }
  ) : {}
}

resource "azurerm_role_assignment" "runbook_reader" {
  for_each             = local.reader_scopes
  scope                = each.value
  role_definition_name = "Reader"
  principal_id         = var.automation_account.principal_id
}
