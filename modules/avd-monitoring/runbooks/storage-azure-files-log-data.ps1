<#
.SYNOPSIS
    Writes quota and usage of the file shares on the profile storage accounts for the monitoring.

.DESCRIPTION
    Based on Get-StorAcctInfo.ps1 of the Azure Monitor Baseline Alerts (AMBA) AVD pattern, with these changes:
    - Pipe-separated output with the storage account ID first (the rules attach to the storage account),
      the share ID last.
    - Numbers formatted with the invariant culture and rounded.
    - Shares without quota are reported with 100 % free instead of a division by zero.

    Runs in the customer's automation account with its system-assigned managed identity.
    The job output reaches the Log Analytics workspace through the JobStreams diagnostic setting
    and is parsed by topics/storage/azure-files/snippets/storage-log-data.kql.

    Output format, one line per share, fields separated by "|":
      <StorageAccountId>|<StorageAccountName>|<ShareName>|<QuotaGB>|<UsedGB>|<PercentFree>|<ShareResourceId>

    Changing the format requires the same change in the KQL snippet.

.PARAMETER StorageAccountIds
    Comma-separated resource IDs of the profile storage accounts.

.PARAMETER CloudEnvironment
    Azure environment for Connect-AzAccount.
#>
param(
    [Parameter(Mandatory = $true)][string]$StorageAccountIds,
    [string]$CloudEnvironment = 'AzureCloud'
)

$ErrorActionPreference = 'Stop'
$culture = [System.Globalization.CultureInfo]::InvariantCulture

Connect-AzAccount -Identity -Environment $CloudEnvironment | Out-Null

$accountIds = $StorageAccountIds.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }

foreach ($accountId in $accountIds) {
    # /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<name>
    $parts = $accountId.Split('/')
    $subscriptionId = $parts[2]
    $resourceGroup = $parts[4]
    $accountName = $parts[8]

    if ((Get-AzContext).Subscription.Id -ne $subscriptionId) {
        Set-AzContext -SubscriptionId $subscriptionId | Out-Null
    }

    foreach ($share in Get-AzRmStorageShare -ResourceGroupName $resourceGroup -StorageAccountName $accountName) {
        $usage = Get-AzRmStorageShare -ResourceGroupName $resourceGroup -StorageAccountName $accountName -Name $share.Name -GetShareUsage
        $quotaGb = [double]$usage.QuotaGiB
        $usedGb = [Math]::Round([double]$usage.ShareUsageBytes / 1GB, 2)
        $percentFree = if ($quotaGb -gt 0) { [Math]::Round(100 - ($usedGb / $quotaGb * 100), 1) } else { 100 }

        Write-Output ([string]::Format($culture, '{0}|{1}|{2}|{3}|{4}|{5}|{6}',
                $accountId, $accountName, $share.Name, $quotaGb, $usedGb, $percentFree, $usage.Id))
    }
}
