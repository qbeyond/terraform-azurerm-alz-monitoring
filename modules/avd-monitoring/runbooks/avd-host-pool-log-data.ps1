<#
.SYNOPSIS
    Writes AVD host pool load and the status of assigned personal session hosts for the monitoring.

.DESCRIPTION
    Based on Get-HostPoolInfo.ps1 of the Azure Monitor Baseline Alerts (AMBA) AVD pattern, with these changes:
    - Restricted to the given resource groups instead of the whole subscription.
    - One output line per personal host instead of a JSON blob (the AMBA version fails with more than one
      unhealthy host and its multi-line JSON breaks the pipe-separated format).
    - Numbers formatted with the invariant culture, load as integer percent.
    - Load is 100 when users are connected but no host is available and allows new sessions (AMBA divides by zero).

    Runs in the customer's automation account with its system-assigned managed identity.
    The job output reaches the Log Analytics workspace through the JobStreams diagnostic setting
    and is parsed by topics/avd/host-pool/snippets/host-pool-log-data.kql.

    Output format, one line per record, fields separated by "|":
      HostPool|<HostPoolId>|<HostPoolName>|<ResourceGroup>|<HostPoolType>|<MaxSessionLimit>|<NumberHosts>|<SessionsTotal>|<SessionsActive>|<SessionsDisconnected>|<SessionsAvailable>|<LoadPercent>
      PersonalHost|<HostPoolId>|<HostPoolName>|<SessionHostName>|<VmResourceId>|<AssignedUser>|<Status>

    Changing the format requires the same change in the KQL snippet.

.PARAMETER SubscriptionId
    Subscription of the host pools.

.PARAMETER ResourceGroupNames
    Comma-separated resource groups that contain host pools.

.PARAMETER CloudEnvironment
    Azure environment for Connect-AzAccount.
#>
param(
    [Parameter(Mandatory = $true)][string]$SubscriptionId,
    [Parameter(Mandatory = $true)][string]$ResourceGroupNames,
    [string]$CloudEnvironment = 'AzureCloud'
)

$ErrorActionPreference = 'Stop'
$culture = [System.Globalization.CultureInfo]::InvariantCulture

Connect-AzAccount -Identity -Environment $CloudEnvironment | Out-Null
Set-AzContext -SubscriptionId $SubscriptionId | Out-Null

$resourceGroups = $ResourceGroupNames.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }

foreach ($resourceGroup in $resourceGroups) {
    foreach ($pool in Get-AzWvdHostPool -ResourceGroupName $resourceGroup -SubscriptionId $SubscriptionId) {
        $sessionHosts = @(Get-AzWvdSessionHost -HostPoolName $pool.Name -ResourceGroupName $resourceGroup -SubscriptionId $SubscriptionId)
        $sessions = @(Get-AzWvdUserSession -HostPoolName $pool.Name -ResourceGroupName $resourceGroup -SubscriptionId $SubscriptionId)

        # As in AMBA: active and disconnected count only sessions with a user.
        $total = $sessions.Count
        $active = @($sessions | Where-Object { $_.SessionState -eq 'Active' -and $_.UserPrincipalName }).Count
        $disconnected = @($sessions | Where-Object { $_.SessionState -eq 'Disconnected' -and $_.UserPrincipalName }).Count

        # As in AMBA: capacity counts only hosts that are available and allow new sessions.
        $usableHosts = @($sessionHosts | Where-Object { $_.Status -eq 'Available' -and $_.AllowNewSession }).Count
        $capacity = $pool.MaxSessionLimit * $usableHosts
        $available = $capacity - $total
        $load = if ($total -eq 0) { 0 } elseif ($capacity -le 0) { 100 } else { [int][Math]::Round(100 * $total / $capacity) }

        Write-Output ([string]::Format($culture, 'HostPool|{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}|{8}|{9}|{10}',
                $pool.Id, $pool.Name, $resourceGroup, $pool.HostPoolType, $pool.MaxSessionLimit,
                $sessionHosts.Count, $total, $active, $disconnected, $available, $load))

        if ($pool.HostPoolType -eq 'Personal') {
            foreach ($sessionHost in $sessionHosts | Where-Object { $_.AssignedUser }) {
                $hostName = $sessionHost.Name.Split('/')[-1]
                Write-Output ([string]::Format($culture, 'PersonalHost|{0}|{1}|{2}|{3}|{4}|{5}',
                        $pool.Id, $pool.Name, $hostName, $sessionHost.ResourceId, $sessionHost.AssignedUser, $sessionHost.Status))
            }
        }
    }
}
