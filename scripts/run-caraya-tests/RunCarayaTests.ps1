<#
.SYNOPSIS
    Run Caraya test VIs inside one Windows LabVIEW container.

.NOTES
    [REQ-052] Run each listed VI, or each VI directly in a listed folder, and write one JUnit report.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$TestPaths,

    [Parameter(Mandatory = $true)]
    [string]$MinimumSupportedLVVersion,

    [Parameter(Mandatory = $true)]
    [string]$SupportedBitness,

    [Parameter(Mandatory = $false)]
    [string]$ReportPath = 'caraya-junit.xml',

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
. (Join-Path $PSScriptRoot 'CarayaArgs.ps1')

$stage = $null
try {
    $workspace = (Get-Location).Path
    $relativeVis = Expand-CarayaTestVis -Workspace $workspace -TestPaths (Get-CarayaTestPathList -TestPaths $TestPaths)
    $containerVis = @()
    foreach ($vi in $relativeVis) {
        $containerVis += ConvertTo-ContainerWorkspacePath -RelativePath $vi
    }
    $containerReport = ConvertTo-ContainerWorkspacePath -RelativePath $ReportPath
    Write-Information ("Running {0} Caraya VI(s)." -f $containerVis.Count) -InformationAction Continue
    Write-Information "JUnit report: $containerReport" -InformationAction Continue

    $stage = Join-Path $env:TEMP "caraya-$(New-Guid)"
    New-Item -Path $stage -ItemType Directory -Force | Out-Null
    Copy-Item -Path (Join-Path $PSScriptRoot 'CarayaArgs.ps1') -Destination $stage -Force
    Copy-Item -Path (Join-Path $PSScriptRoot 'run-caraya-tests-inner.ps1') -Destination $stage -Force
    Set-Content -Path (Join-Path $stage 'tests.txt') -Value $containerVis -Encoding unicode

    # g-cli selects LabVIEW with --lv-ver. SupportedBitness stays on the action contract.
    Write-Information "LabVIEW $MinimumSupportedLVVersion ($SupportedBitness-bit) via g-cli" -InformationAction Continue
    $argumentList = @()
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'LabVIEWVersion' -Value $MinimumSupportedLVVersion
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'TestsFile' -Value 'C:\scripts\tests.txt'
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'ReportPath' -Value $containerReport

    Invoke-WindowsContainerScript `
        -DockerImage $DockerImage `
        -ImageTag $ImageTag `
        -InnerScriptDirectory $stage `
        -InnerScriptName 'run-caraya-tests-inner.ps1' `
        -ArgumentList $argumentList `
        -Workspace $workspace `
        -SkipPullIfPresent:$SkipPullIfPresent

    $reportRelative = $ReportPath -replace '\\', [System.IO.Path]::DirectorySeparatorChar
    $hostReport = Join-Path $workspace ($reportRelative -replace '/', [System.IO.Path]::DirectorySeparatorChar)
    if (-not (Test-Path -LiteralPath $hostReport)) {
        throw "Caraya JUnit report was not written: $hostReport"
    }
    if (Test-CarayaJUnitFailed -ReportPath $hostReport) {
        throw "Caraya reported failing tests in $hostReport"
    }
    Write-Information 'Caraya tests succeeded' -InformationAction Continue
    exit 0
}
catch {
    Write-Error "RunCarayaTests failed: $_"
    exit 1
}
finally {
    if ($stage -and (Test-Path -LiteralPath $stage)) {
        Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    }
}
