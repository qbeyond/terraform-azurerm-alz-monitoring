locals {
  active_services = {
    managed_os       = true
    active_directory = true
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "example" {
  name     = "rg-Monitor-dev-01"
  location = "westeurope"
}

resource "azurerm_log_analytics_workspace" "example" {
  name                = "law-cust-Management-Monitor-01"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
}

resource "azurerm_automation_account" "example" {
  name                = "aac-Management-Monitor-dev-01"
  sku_name            = "Basic"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name
}

module "monitor" {
  source                  = "../.."
  log_analytics_workspace = azurerm_log_analytics_workspace.example
  active_services         = local.active_services

  additional_regions = ["northeurope"]
  event_pipeline_config = {
    enabled                 = true
    name                    = "QBY EventPipeline"
    service_uri             = "https://qbeyond.de/Webhook?code={{secret}}}&clientid=fctkey-cust-prd-eventpipeline-01"
    service_uri_integration = "https://qbeyond.de/WebhookIntegration?code={{secret}}}&clientid=fctkey-cust-int-eventpipeline-01"
  }

  automation_account = azurerm_automation_account.example
  secret             = "impressum"
  secret_integration = "integration"
  tags = {
    "MyTagName" = "MyTagValue"
  }

  aac_management = {
    id = "/subscriptions/e7875268-7f71-4deb-a46d-8d99dcac5c4d/resourceGroups/rg-Management-prd-01/providers/Microsoft.Automation/automationAccounts/aac-Management-Management-prd-01"
    name = "aac-Management-Management-prd-01"
    resource_group_name = "rg-Management-prd-01"
  }

  avd_monitoring_config = {
    action_groups = ["EventPipelineForwarder_AG_2"]
    resource_group_ids = [
      "/subscriptions/b1413e59-0d53-4051-aca6-facce7321546/resourceGroups/rg-avdserviceobjects-prd-01",
    ]
    resource_group_names = ["rg-AVDServiceObjects-prd-01"]
    subscription_id = "b1413e59-0d53-4051-aca6-facce7321546"
    storage_account_ids = [
      "/subscriptions/b1413e59-0d53-4051-aca6-facce7321546/resourceGroups/rg-AVDStorage-prd-01/providers/Microsoft.Storage/storageAccounts/stafsdalliavd01",
      "/subscriptions/b1413e59-0d53-4051-aca6-facce7321546/resourceGroups/rg-AVDAIBdalliSharedResources-prd-01/providers/Microsoft.Storage/storageAccounts/rgavdaibdallisharedresou",
    ]
  }
}
