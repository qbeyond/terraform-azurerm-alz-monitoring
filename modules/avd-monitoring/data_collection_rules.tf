# Data collection rule for the session hosts: FSLogix events (part fslogix) and free disk space (part session_host).
# AVD Insights does not collect these, and the AMBA AVD pattern creates no data collection rule.
resource "azurerm_monitor_data_collection_rule" "session_hosts" {
  count               = var.data_collection.enabled && (var.packages.fslogix || var.packages.session_host) ? 1 : 0
  name                = "dcr-${var.environment}-avd-SessionHosts-01"
  resource_group_name = coalesce(var.data_collection.resource_group_name, var.log_analytics_workspace.resource_group_name)
  location            = local.location
  description         = "Windows events and performance counters of the AVD session hosts for the AVD monitoring."
  tags                = var.tags

  destinations {
    log_analytics {
      name                  = "law"
      workspace_resource_id = var.log_analytics_workspace.id
    }
  }

  data_flow {
    streams      = ["Microsoft-Event", "Microsoft-Perf"]
    destinations = ["law"]
  }

  data_sources {
    windows_event_log {
      name    = "fslogix-admin"
      streams = ["Microsoft-Event"]
      # 33, 34 profile free; 40, 52 attach failed; 43 network; 60 service disabled
      x_path_queries = ["Microsoft-FSLogix-Apps/Admin!*[System[(EventID=33 or EventID=34 or EventID=40 or EventID=43 or EventID=52 or EventID=60)]]"]
    }

    windows_event_log {
      name    = "fslogix-operational"
      streams = ["Microsoft-Event"]
      # 51 container in use by another VM
      x_path_queries = ["Microsoft-FSLogix-Apps/Operational!*[System[(EventID=51)]]"]
    }

    performance_counter {
      name                          = "logical-disk-free"
      streams                       = ["Microsoft-Perf"]
      sampling_frequency_in_seconds = 60
      counter_specifiers            = ["\\LogicalDisk(*)\\% Free Space"]
    }
  }
}

resource "azurerm_monitor_data_collection_rule_association" "session_hosts" {
  for_each                = length(azurerm_monitor_data_collection_rule.session_hosts) > 0 ? var.data_collection.vm_ids : {}
  name                    = "dcra-avd-session-hosts"
  target_resource_id      = each.value
  data_collection_rule_id = azurerm_monitor_data_collection_rule.session_hosts[0].id
}
