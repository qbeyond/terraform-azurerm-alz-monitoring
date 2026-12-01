variable "log_analytics_workspace" {
  type = object({
    id                  = string
    name                = string
    resource_group_name = string
    location            = string
    workspace_id        = string
    primary_shared_key  = string
  })
  nullable    = false
  description = <<-DOC
  ```
  Log Analytics Worksapce that all VMs are connected to for monitoring.
  {
    id                  = ID of the Log Analytics Workspace.
    name                = Name of the Log Analytics Workspace.
    resource_group_name = Resource group name of the Log Analytics Workspace.
    location            = Location of the Log Analytics Workspace.
    workspace_id        = Workspace ID of the Log Analytics Workspace.
    primary_shared_key  = Primary shared key of the Log Analytics Workspace.
  }
  ```
  DOC
}

variable "environment" {
  type        = string
  default     = "prd"
  description = "Environment part of the alert rule names (alr-<environment>-...)."
}

variable "packages" {
  type = object({
    host_pool    = optional(bool, true)
    fslogix      = optional(bool, true)
    session_host = optional(bool, true)
    storage      = optional(bool, true)
  })
  default     = {}
  description = <<-DOC
  ```
  On/off switch per part. A disabled part creates none of its rules, runbooks or schedules.
    host_pool    : host pool load, no resources, session host health, (optional) personal hosts, connection errors
    fslogix      : FSLogix events from the session hosts (needs the data collection rule)
    session_host : CPU, memory, OS disk (metrics) and free disk space (needs the data collection rule)
    storage      : Azure Files profile storage (metrics) and free share space (runbook)
  ```
  DOC
}

variable "optional_rules" {
  type        = list(string)
  default     = []
  description = "Keys of optional rules (tier = optional in locals.tf) to deploy in addition to the standard rules. The export contains standard rules only unless it was built with --with-optional."
}

variable "disabled_rules" {
  type        = list(string)
  default     = []
  description = "Keys of standard rules (locals.tf) that are not deployed."
}

variable "alerts_enabled" {
  type        = bool
  default     = false
  description = "Create the alert rules enabled. false creates them disabled, so they can be checked in the portal before they raise events."
}

variable "action_group_names" {
  type        = list(string)
  nullable    = false
  description = "Names of existing action groups the alerts are sent to, e.g. EventPipelineForwarder_AG_1 (created by terraform-azurerm-alz-monitoring)."
}

variable "action_group_resource_group_name" {
  type        = string
  default     = null
  description = "Resource group of the action groups. Default: resource group of the workspace (where alz-monitoring creates them)."
}

variable "location" {
  type        = string
  default     = null
  description = "Azure region of the session hosts and storage accounts, needed by multi-resource metric alerts. Default: workspace region."
}

variable "session_host_resource_group_ids" {
  type        = list(string)
  default     = []
  description = "Resource group IDs that contain the session host VMs (scope of the session host metric alerts)."
}

variable "host_pool_subscription_id" {
  type        = string
  default     = null
  description = "Subscription of the host pools, passed to runbook UdAvdHostPoolLogData."
}

variable "host_pool_resource_group_names" {
  type        = list(string)
  default     = []
  description = "Resource groups that contain the host pools, passed to runbook UdAvdHostPoolLogData."
}

variable "storage_account_ids" {
  type        = list(string)
  default     = []
  description = "Resource IDs of the profile storage accounts (scope of the storage metric alerts and input of runbook UdAvdStorageLogData)."
}

variable "automation_account" {
  type = object({
    id                  = string
    name                = string
    resource_group_name = string
    location            = optional(string)
    principal_id        = optional(string)
  })
  default     = null
  description = <<-DOC
  ```
  Existing automation account for the runbooks (may be in a different resource group than the workspace).
  Required when the host_pool or storage part is enabled, because their load and free share rules read the runbook output.
  location defaults to the region of the session hosts (var.location).
  principal_id is the system-assigned identity, only needed with create_role_assignments.
  ```
  DOC
}

variable "create_job_streams_diagnostic_setting" {
  type        = bool
  default     = false
  description = "Create the diagnostic setting that sends the runbook output (JobStreams) of the automation account to the workspace. Disable when one already exists."
}

variable "create_role_assignments" {
  type        = bool
  default     = false
  description = "Grant the automation account identity Reader on the host pool resource groups and storage accounts. Needs User Access Administrator for the deploying identity."
}

variable "data_collection" {
  type = object({
    enabled             = optional(bool, false)
    resource_group_name = optional(string)
    vm_ids              = optional(map(string), {})
  })
  default     = {}
  description = <<-DOC
  ```
  Data collection rule for the session hosts (FSLogix events, free disk space).
    enabled             : create the rule. Leave false when the events and the counter are already collected.
    resource_group_name : default resource group of the workspace
    vm_ids              : session host VM IDs to associate, keyed by a stable name. Leave empty when associations come from a policy.
  ```
  DOC
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags for all created resources."
}
