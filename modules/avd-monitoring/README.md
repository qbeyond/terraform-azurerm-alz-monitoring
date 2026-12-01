# AVD monitoring (standalone Terraform part)

Alert rules, runbooks and an optional data collection rule for Azure Virtual Desktop. The layout follows
[terraform-azurerm-alz-monitoring](https://github.com/qbeyond/terraform-azurerm-alz-monitoring): one `.kusto` file per
log alert in `queries/`, a rule map in `locals.tf`, and `azurerm_monitor_scheduled_query_rules_alert_v2` with the
`RawData` dimension and `_ResourceId` as resource ID column. Unlike alz-monitoring it is not referenced from a
registry: the folder is copied into the target repository and called as a local module.

Source of the rules: `ud-azure-monitoring-infra` (`topics/avd/*`, `topics/storage/azure-files`). The queries are
rendered there with all values filled in, so they can be run in Log Analytics as they are.

## Contents

| Path | Purpose |
|---|---|
| `queries/*.kusto` | One query per log alert rule (team standard, variant 2: `_ResourceId` + `RawData`) |
| `locals.tf` | Rule catalog: log rules, metric rules, runbooks (part, tier, frequency, window, thresholds) |
| `main.tf` | Rule selection, action group lookup, log alert rules |
| `metric_alerts.tf` | Metric alert rules with the 12 custom properties (team standard, variant 3) |
| `automation.tf` | Runbooks, hourly schedules with offsets, JobStreams diagnostic setting, optional Reader role assignments |
| `data_collection_rules.tf` | Optional data collection rule for FSLogix events and free disk space |
| `runbooks/*.ps1` | `UdAvdHostPoolLogData` (host pool load, personal hosts), `UdAvdStorageLogData` (share quota and usage) |
| `examples/qby/main.tf` | Module call for the QBY pilot |

## Add to the target repository

1. Copy this folder into the target repository, e.g. as `avd-monitoring/` next to the root module.
2. Copy the module block from `examples/qby/main.tf` into the root module and fill in the `<...>` values.
   Use the same workspace as the alz-monitoring module.
3. `terraform init` (adds the `time` provider), then `terraform plan`.
4. Deploy with `alerts_enabled = false`, check the rules in the portal (run the queries in Log Analytics),
   then set `alerts_enabled = true`.

## Switches

| Variable | Effect |
|---|---|
| `packages` | On/off per part: `host_pool`, `fslogix`, `session_host`, `storage` |
| `optional_rules` | Optional rules to deploy in addition. This export contains standard rules only; export again with `--with-optional` to add them |
| `disabled_rules` | Standard rules to leave out |
| `alerts_enabled` | Rules are created enabled or disabled (default disabled) |
| `automation_account` | Existing automation account, any resource group. Required for `host_pool` and `storage` |
| `create_job_streams_diagnostic_setting` | Sends runbook output to the workspace (default on; turn off if one exists) |
| `create_role_assignments` | Reader for the automation account identity on host pool RGs and storage accounts |
| `data_collection` | Create the data collection rule and optionally associate VMs |

## Rules

| Key | Monitor name | Part | Tier | Kind |
|---|---|---|---|---|
| `avd-fslogix-attach-failed` | AZ_AVD_FSLOGIX_ATTACH | fslogix | standard | log |
| `avd-fslogix-profile-free` | AZ_AVD_FSLOGIX_PROFILE_FREE | fslogix | standard | log |
| `avd-host-pool-health-check-failure` | AZ_AVD_SESSIONHOST_HEALTH | host_pool | standard | log |
| `avd-host-pool-load` | AZ_AVD_HOSTPOOL_LOAD | host_pool | standard | log |
| `avd-host-pool-no-resources` | AZ_AVD_HOSTPOOL_NORESOURCES | host_pool | standard | log |
| `avd-session-host-disk-free` | AZ_AVD_SESSIONHOST_DISK_FREE | session_host | standard | log |
| `storage-azure-files-share-free` | AZ_AVD_STORAGE_SHARE_FREE | storage | standard | log |
| `avd-session-host-cpu` | AZ_AVD_SESSIONHOST_CPU | session_host | standard | metric |
| `avd-session-host-memory` | AZ_AVD_SESSIONHOST_MEMORY | session_host | standard | metric |
| `storage-azure-files-availability` | AZ_AVD_STORAGE_AVAILABILITY | storage | standard | metric |

## Prerequisites

- AVD diagnostic settings of the host pools send the WVD tables to the workspace (WVDConnections, WVDErrors,
  WVDAgentHealthStatus).
- The FSLogix events and the counter `\LogicalDisk(*)\% Free Space` reach the workspace (own data collection rule
  or `data_collection.enabled = true`).
- The system-assigned identity of the automation account has Reader on the host pool resource groups and the
  storage accounts, and the modules `Az.Accounts`, `Az.DesktopVirtualization` and `Az.Storage` are available
  in the automation account (PowerShell 7.2).
- The action groups in `action_group_names` exist (created by alz-monitoring in the workspace resource group).

## Open points

- Which forwarder action group (`EventPipelineForwarder_AG_1` or `_AG_2`) is the target for the pilot, and
  whether test events need a separate integration action group.
- Terraform state storage and deploying identity for the target repository.
