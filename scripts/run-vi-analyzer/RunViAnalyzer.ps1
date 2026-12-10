<#
.SYNOPSIS
    Run VI Analyzer with LabVIEWCLI inside a Windows LabVIEW container.

.NOTES
    [REQ-047] Run VI Analyzer inside the Windows LabVIEW container and summarize the HTML report.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$MinimumSupportedLVVersion,

    [Parameter(Mandatory = $true)]
    [string]$SupportedBitness,

    [Parameter(Mandatory = $true)]
    [string]$ConfigPath,

    [Parameter(Mandatory = $false)]
    [string]$ReportPath = 'vi-analyzer-report.htm',

    [Parameter(Mandatory = $false)]
    [string]$DockerImage = 'nationalinstruments/labview',

    [Parameter(Mandatory = $false)]
    [string]$ImageTag = '2026q1-windows',

    [Parameter(Mandatory = $false)]
    [switch]$SkipPullIfPresent
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..' 'labview-cli-docker' 'WindowsContainer.ps1')
. (Join-Path $PSScriptRoot 'ParseViaReport.ps1')

try {
    $labviewPath = Get-ContainerLabVIEWExecutable -Version $MinimumSupportedLVVersion -Bitness $SupportedBitness
    $containerConfig = ConvertTo-ContainerWorkspacePath -RelativePath $ConfigPath
    $containerReport = ConvertTo-ContainerWorkspacePath -RelativePath $ReportPath
    Write-Information "VI Analyzer config: $containerConfig" -InformationAction Continue
    Write-Information "VI Analyzer report: $containerReport" -InformationAction Continue

    $argumentList = @()
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'LabVIEWPath' -Value $labviewPath
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'ConfigPath' -Value $containerConfig
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'ReportPath' -Value $containerReport
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'ReportSaveType' -Value 'HTML'

    Invoke-WindowsContainerScript `
        -DockerImage $DockerImage `
        -ImageTag $ImageTag `
        -InnerScriptDirectory $PSScriptRoot `
        -InnerScriptName 'run-vi-analyzer-inner.ps1' `
        -ArgumentList $argumentList `
        -SkipPullIfPresent:$SkipPullIfPresent

    $hostReport = Join-Path (Get-Location) $ReportPath
    if (-not (Test-Path $hostReport)) {
        throw "VI Analyzer report was not written: $hostReport"
    }
    $html = Get-Content -Path $hostReport -Raw
    Add-ActionStepSummary -Markdown (Get-ViaReportMarkdown -Html $html)
    Write-Information 'VI Analyzer succeeded' -InformationAction Continue
    exit 0
}
catch {
    Write-Error "RunViAnalyzer failed: $_"
    exit 1
}
