# Rule catalog of the AVD monitoring, generated from ud-azure-monitoring-infra (topics/).
# Change rules there and export again, or edit here if this copy is maintained by hand from now on.
#
# package : on/off switch in var.packages
# tier    : standard rules are always deployed with their package, optional rules only when listed in var.optional_rules

locals {
  query_path = "${path.module}/queries"

  # Log alert rules (scheduled query rules on the workspace). One rule per query; the query sets the event severity
  # per row, severity below is only the Azure rule severity.
  log_rules = {
    "avd-fslogix-attach-failed" = {
      name                 = "avdfslattach-sh-law-event-crit"
      package              = "fslogix"
      tier                 = "standard"
      monitor_name         = "AZ_AVD_FSLOGIX_ATTACH"
      description          = "The profile container could not be attached (FSLogix events 40 and 52)."
      query_path           = "${local.query_path}/avd-fslogix-attach-failed.kusto"
      severity             = 1
      frequency            = "PT5M"
      time_window          = "P1D"
      target_resource_type = "Microsoft.Compute/virtualMachines"
    }
    "avd-fslogix-profile-free" = {
      name                 = "avdfslprofilefree-sh-law-event-crit"
      package              = "fslogix"
      tier                 = "standard"
      monitor_name         = "AZ_AVD_FSLOGIX_PROFILE_FREE"
      description          = "The profile container of a user is almost full (FSLogix events 34 below 5 % and 33 below 2 % free)."
      query_path           = "${local.query_path}/avd-fslogix-profile-free.kusto"
      severity             = 1
      frequency            = "PT5M"
      time_window          = "PT5M"
      target_resource_type = "Microsoft.Compute/virtualMachines"
    }
    "avd-host-pool-health-check-failure" = {
      name                 = "avdhealthcheck-sh-law-wvd-crit"
      package              = "host_pool"
      tier                 = "standard"
      monitor_name         = "AZ_AVD_SESSIONHOST_HEALTH"
      description          = "A session host fails the AVD health checks but still accepts new sessions."
      query_path           = "${local.query_path}/avd-host-pool-health-check-failure.kusto"
      severity             = 1
      frequency            = "PT15M"
      time_window          = "PT15M"
      target_resource_type = "Microsoft.DesktopVirtualization/hostpools"
    }
    "avd-host-pool-load" = {
      name                 = "avdhostpoolload-hp-law-runbook-crit"
      package              = "host_pool"
      tier                 = "standard"
      monitor_name         = "AZ_AVD_HOSTPOOL_LOAD"
      description          = "Share of occupied sessions per host pool, from runbook UdAvdHostPoolLogData."
      query_path           = "${local.query_path}/avd-host-pool-load.kusto"
      severity             = 1
      frequency            = "PT5M"
      time_window          = "PT30M"
      target_resource_type = "Microsoft.DesktopVirtualization/hostpools"
    }
    "avd-host-pool-no-resources" = {
      name                 = "avdnoresources-hp-law-wvd-crit"
      package              = "host_pool"
      tier                 = "standard"
      monitor_name         = "AZ_AVD_HOSTPOOL_NORESOURCES"
      description          = "A user wanted to connect but no healthy session host was available."
      query_path           = "${local.query_path}/avd-host-pool-no-resources.kusto"
      severity             = 1
      frequency            = "PT15M"
      time_window          = "PT15M"
      target_resource_type = "Microsoft.DesktopVirtualization/hostpools"
    }
    "avd-session-host-disk-free" = {
      name                 = "avddiskfree-sh-law-perf-crit"
      package              = "session_host"
      tier                 = "standard"
      monitor_name         = "AZ_AVD_SESSIONHOST_DISK_FREE"
      description          = "Free space on the local drives of the session hosts in percent, excluding the temporary drive."
      query_path           = "${local.query_path}/avd-session-host-disk-free.kusto"
      severity             = 1
      frequency            = "PT15M"
      time_window          = "PT15M"
      target_resource_type = "Microsoft.Compute/virtualMachines"
    }
    "storage-azure-files-share-free" = {
      name                 = "avdsharefree-st-law-runbook-crit"
      package              = "storage"
      tier                 = "standard"
      monitor_name         = "AZ_AVD_STORAGE_SHARE_FREE"
      description          = "Free space of the FSLogix profile share in percent, from runbook UdAvdStorageLogData."
      query_path           = "${local.query_path}/storage-azure-files-share-free.kusto"
      severity             = 1
      frequency            = "PT10M"
      time_window          = "PT1H"
      target_resource_type = "Microsoft.Storage/storageAccounts"
    }
  }

  # Metric alert rules. One Azure alert per rule, level and scope; the custom properties carry the event fields
  # (team standard, variant 3). scope selects the targets: session_host_resource_groups, storage_accounts or file_services.
  metric_rules = {
    "avd-session-host-cpu" = {
      name                   = "avdcpu-sh-met-cpu"
      package                = "session_host"
      tier                   = "standard"
      monitor_package        = "AZ_AVD"
      monitor_name           = "AZ_AVD_SESSIONHOST_CPU"
      description            = "Average CPU of a session host in the window."
      target_resource_type   = "Microsoft.Compute/virtualMachines"
      metric_namespace       = "Microsoft.Compute/virtualMachines"
      metric_name            = "Percentage CPU"
      aggregation            = "Average"
      operator               = "GreaterThan"
      frequency              = "PT5M"
      window                 = "PT15M"
      scope                  = "session_host_resource_groups"
      levels                 = { warning = 85, critical = 95 }
      affected_entity        = "Percentage CPU"
      additional_information = "CPU of the session host is high. Check user sessions and processes on the host."
      event_rule_reference   = "EPR0018"
      promote_to             = "AZ_SC_ManagedAzure"
      dimensions             = []
    }
    "avd-session-host-memory" = {
      name                   = "avdmemory-sh-met-memory"
      package                = "session_host"
      tier                   = "standard"
      monitor_package        = "AZ_AVD"
      monitor_name           = "AZ_AVD_SESSIONHOST_MEMORY"
      description            = "Available memory of a session host (2 GB warning, 1 GB critical)."
      target_resource_type   = "Microsoft.Compute/virtualMachines"
      metric_namespace       = "Microsoft.Compute/virtualMachines"
      metric_name            = "Available Memory Bytes"
      aggregation            = "Average"
      operator               = "LessThanOrEqual"
      frequency              = "PT5M"
      window                 = "PT15M"
      scope                  = "session_host_resource_groups"
      levels                 = { warning = 2147483648, critical = 1073741824 }
      affected_entity        = "Available Memory Bytes"
      additional_information = "Available memory of the session host is low. Check user sessions and processes on the host."
      event_rule_reference   = "EPR0018"
      promote_to             = "AZ_SC_ManagedAzure"
      dimensions             = []
    }
    "storage-azure-files-availability" = {
      name                   = "avdstavailability-st-met-availability"
      package                = "storage"
      tier                   = "standard"
      monitor_package        = "AZ_AVD"
      monitor_name           = "AZ_AVD_STORAGE_AVAILABILITY"
      description            = "Availability of the profile storage account (platform metric Availability)."
      target_resource_type   = "Microsoft.Storage/storageAccounts"
      metric_namespace       = "Microsoft.Storage/storageAccounts"
      metric_name            = "Availability"
      aggregation            = "Average"
      operator               = "LessThanOrEqual"
      frequency              = "PT5M"
      window                 = "PT5M"
      scope                  = "storage_accounts"
      levels                 = { critical = 99 }
      affected_entity        = "Availability"
      additional_information = "Availability of the profile storage account is below the threshold. Check the storage account health and Azure Service Health."
      event_rule_reference   = "EPR0016"
      promote_to             = "AZ_SC_ManagedAzure"
      dimensions             = []
    }
  }

  # Runbooks that write the data for the runbook-based log rules. interval_minutes is reached with hourly
  # schedules at offsets, because an automation schedule runs at most once per hour.
  runbooks = {
    "UdAvdHostPoolLogData" = {
      package          = "host_pool"
      description      = "Writes host pool load and the status of assigned personal session hosts as pipe-separated output lines. Based on AMBA Get-HostPoolInfo.ps1 (see docs/amba-comparison.md)."
      runbook_type     = "PowerShell72"
      script_path      = "${path.module}/runbooks/avd-host-pool-log-data.ps1"
      interval_minutes = 5
    }
    "UdAvdStorageLogData" = {
      package          = "storage"
      description      = "Writes quota and usage of every file share of the profile storage accounts as pipe-separated output lines. Based on AMBA Get-StorAcctInfo.ps1 (see docs/amba-comparison.md)."
      runbook_type     = "PowerShell72"
      script_path      = "${path.module}/runbooks/storage-azure-files-log-data.ps1"
      interval_minutes = 15
    }
  }
}
