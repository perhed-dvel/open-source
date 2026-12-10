<#
.SYNOPSIS
    Compare changed VIs with LabVIEWCLI CreateComparisonReport inside a Windows container.

.NOTES
    [REQ-048] Create HTML comparison reports for LabVIEW files changed from a base ref.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$MinimumSupportedLVVersion,

    [Parameter(Mandatory = $true)]
    [string]$SupportedBitness,

    [Parameter(Mandatory = $true)]
    [string]$BaseRef,

    [Parameter(Mandatory = $false)]
    [string]$ReportDirectory = 'comparison-reports',

    [Parameter(Mandatory = $false)]
    [string]$ReportType = 'HTMLSingleFile',

    [Parameter(Mandatory = $false)]
    [bool]$FailOnDifference = $false,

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
. (Join-Path $PSScriptRoot 'ComparisonReport.ps1')

function Export-GitBlob {
    param(
        [Parameter(Mandatory)][string]$BaseRef,
        [Parameter(Mandatory)][string]$GitPath,
        [Parameter(Mandatory)][string]$Destination
    )
    $gitPath = $GitPath -replace '\\', '/'
    $parent = Split-Path -Parent $Destination
    if ($parent -and -not (Test-Path $parent)) {
        New-Item -Path $parent -ItemType Directory -Force | Out-Null
    }
    $showArg = "${BaseRef}:${gitPath}"
    cmd.exe /d /c "git show `"$showArg`" > `"$Destination`""
    if ($LASTEXITCODE -ne 0) {
        throw "git show failed for $showArg (exit code: $LASTEXITCODE)"
    }
}

$scratch = Join-Path (Get-Location) '.vi-compare'
$failed = $false

try {
    $nameStatus = & git -c core.quotepath=false diff --name-status "${BaseRef}...HEAD"
    if ($LASTEXITCODE -ne 0) {
        throw "git diff --name-status ${BaseRef}...HEAD failed with exit code $LASTEXITCODE"
    }

    $groups = Get-LabVIEWDiffGroups -NameStatusLines @($nameStatus)
    $labviewPath = Get-ContainerLabVIEWExecutable -Version $MinimumSupportedLVVersion -Bitness $SupportedBitness
    $summaryRows = @()

    if (@($groups.Modified).Count -gt 0) {
        New-Item -Path $scratch -ItemType Directory -Force | Out-Null
        $baseRoot = Join-Path $scratch 'base'
        New-Item -Path $baseRoot -ItemType Directory -Force | Out-Null
        $reportRoot = Join-Path (Get-Location) $ReportDirectory
        New-Item -Path $reportRoot -ItemType Directory -Force | Out-Null

        $manifest = @()
        foreach ($file in @($groups.Modified)) {
            $baseFile = Join-Path $baseRoot ($file.BasePath -replace '/', '\')
            $baseParent = Split-Path -Parent $baseFile
            if ($baseParent) { New-Item -Path $baseParent -ItemType Directory -Force | Out-Null }
            Export-GitBlob -BaseRef $BaseRef -GitPath $file.BasePath -Destination $baseFile

            $reportName = Get-ComparisonReportFileName -RelativePath $file.Path
            $hostReport = Join-Path $ReportDirectory $reportName
            $containerBase = ConvertTo-ContainerWorkspacePath -RelativePath (Join-Path '.vi-compare\base' ($file.BasePath -replace '/', '\'))
            $containerVi2 = ConvertTo-ContainerWorkspacePath -RelativePath ($file.Path -replace '/', '\')
            $containerReport = ConvertTo-ContainerWorkspacePath -RelativePath ($hostReport -replace '/', '\')

            $manifest += [pscustomobject]@{
                RelativePath = $file.Path
                LabVIEWPath  = $labviewPath
                Vi1          = $containerBase
                Vi2          = $containerVi2
                ReportPath   = $containerReport
                ReportType   = $ReportType
                HostReport   = ($hostReport -replace '\\', '/')
            }
        }

        $manifestPath = Join-Path $scratch 'manifest.json'
        $resultsPath = Join-Path $scratch 'results.json'
        $manifest | ConvertTo-Json -Depth 4 | Set-Content -Path $manifestPath -Encoding utf8

        $argumentList = @()
        $argumentList += ConvertTo-QuotedContainerArgument -Name 'ManifestPath' -Value 'C:\workspace\.vi-compare\manifest.json'
        $argumentList += ConvertTo-QuotedContainerArgument -Name 'ResultsPath' -Value 'C:\workspace\.vi-compare\results.json'

        Invoke-WindowsContainerScript `
            -DockerImage $DockerImage `
            -ImageTag $ImageTag `
            -InnerScriptDirectory $PSScriptRoot `
            -InnerScriptName 'compare-vis.ps1' `
            -ArgumentList $argumentList `
            -SkipPullIfPresent:$SkipPullIfPresent

        $resultItems = @(Get-Content -Raw -Path $resultsPath | ConvertFrom-Json)
        foreach ($result in $resultItems) {
            $resultText = 'compared'
            if ([int]$result.ExitCode -ne 0) {
                $resultText = "LabVIEWCLI exited $($result.ExitCode)"
                $failed = $true
            } else {
                $reportFile = Join-Path (Get-Location) ($result.HostReport -replace '/', '\')
                if (-not (Test-Path $reportFile)) {
                    $resultText = 'report missing'
                    $failed = $true
                } elseif ($FailOnDifference) {
                    $content = Get-Content -Path $reportFile -Raw
                    if (Test-ComparisonReportHasDifferences -Content $content) {
                        $resultText = 'differences found'
                        $failed = $true
                    } else {
                        $resultText = 'no differences'
                    }
                }
            }
            $summaryRows += [pscustomobject]@{
                Path   = $result.RelativePath
                Result = $resultText
                Report = $result.HostReport
            }
        }
    }

    $markdown = Get-ComparisonSummaryMarkdown `
        -Modified @($summaryRows) `
        -Added @($groups.Added) `
        -Deleted @($groups.Deleted)
    Add-ActionStepSummary -Markdown $markdown

    if ($failed) {
        throw 'One or more VI comparisons failed'
    }
    exit 0
}
catch {
    Write-Error "CreateComparisonReport failed: $_"
    exit 1
}
finally {
    if (Test-Path $scratch) {
        Remove-Item -Path $scratch -Recurse -Force -ErrorAction SilentlyContinue
    }
}
