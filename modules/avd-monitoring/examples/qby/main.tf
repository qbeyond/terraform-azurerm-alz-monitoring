# Example call for the QBY AVD pilot. Copy this block into the root module of the target repository, next to the
# existing module call of terraform-azurerm-alz-monitoring, and replace the <...> values.

data "azurerm_automation_account" "avd" {
  name                = "<automation account name>"
  resource_group_name = "<automation account resource group>"
}

module "avd_monitoring" {
  source = "./avd-monitoring"

  # Same workspace object as for the alz-monitoring module. Only id, name, resource_group_name and location are used.
  /* log_analytics_workspace = {
    id                  = azurerm_log_analytics_workspace.this.id
    name                = azurerm_log_analytics_workspace.this.name
    resource_group_name = azurerm_log_analytics_workspace.this.resource_group_name
    location            = azurerm_log_analytics_workspace.this.location
  } */

  log_analytics_workspace = var.log_analytics_workspace

  # Created by the alz-monitoring module in the workspace resource group. Open point: which of the two forwarders
  # is the right target for the pilot (see README).
  action_group_names = ["EventPipelineForwarder_AG_1"]

  # Pilot: deploy everything disabled first, check in the portal, then set to true.
  alerts_enabled = false

  packages = {
    host_pool    = true
    fslogix      = true
    session_host = true
    storage      = true
  }
  optional_rules = []

  host_pool_subscription_id      = "ba5f2cc4-3351-401d-bba5-31d8fac7e655"
  host_pool_resource_group_names = ["QBYAVDWIN11-RG", "QBYAVD-RG"]
  session_host_resource_group_ids = [
    "/subscriptions/ba5f2cc4-3351-401d-bba5-31d8fac7e655/resourceGroups/QBYAVDWIN11-RG",
    "/subscriptions/ba5f2cc4-3351-401d-bba5-31d8fac7e655/resourceGroups/QBYAVD-RG",
  ]
  storage_account_ids = [
    "/subscriptions/ba5f2cc4-3351-401d-bba5-31d8fac7e655/resourceGroups/QBYAVD-RG/providers/Microsoft.Storage/storageAccounts/qbyavd",
  ]

  automation_account = {
    id                  = data.azurerm_automation_account.avd.id
    name                = data.azurerm_automation_account.avd.name
    resource_group_name = data.azurerm_automation_account.avd.resource_group_name
  }

  data_collection = {
    enabled = false # true when the FSLogix events and the disk counter are not collected yet
  }
}
