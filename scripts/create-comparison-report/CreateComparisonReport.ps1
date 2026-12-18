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
# Host-only. compare-vis.ps1 also dot-sources ComparisonReportArgs.ps1, and the
# container's Windows PowerShell 5.1 cannot load this path.
. (Join-Path $PSScriptRoot '..' 'list-changed-files' 'ChangedFilesArgs.ps1')
. (Join-Path $PSScriptRoot 'ComparisonReportArgs.ps1')

function Remove-BaseRefWorktree {
    param([Parameter(Mandatory)][string]$Destination)
    if (-not (Test-Path -LiteralPath $Destination)) { return }
    & git worktree remove --force -- $Destination
    if ($LASTEXITCODE -ne 0) {
        Remove-Item -LiteralPath $Destination -Recurse -Force -ErrorAction SilentlyContinue
        & git worktree prune
    }
}

$scratch = Join-Path (Get-Location) '.vi-compare'
$baseRoot = Join-Path $scratch 'base'
$failed = $false

try {
    $groups = Get-ChangedFilesSinceRef -BaseRef $BaseRef -Extensions '.vi,.ctl,.vit'
    $labviewPath = Get-ContainerLabVIEWExecutable -Version $MinimumSupportedLVVersion -Bitness $SupportedBitness
    $summaryRows = @()

    if (@($groups.Modified).Count -gt 0) {
        # Check out the whole base revision so vi1 keeps the same relative
        # subVI paths. A single exported blob cannot resolve its callees.
        New-Item -Path $scratch -ItemType Directory -Force | Out-Null
        Remove-BaseRefWorktree -Destination $baseRoot
        & git worktree add --detach -- $baseRoot $BaseRef
        if ($LASTEXITCODE -ne 0) {
            throw "git worktree add failed for ${BaseRef} (exit code: $LASTEXITCODE)"
        }
        $reportRoot = Join-Path (Get-Location) $ReportDirectory
        New-Item -Path $reportRoot -ItemType Directory -Force | Out-Null

        $manifest = @()
        foreach ($file in @($groups.Modified)) {
            $baseRelative = ($file.BasePath -replace '/', '\').TrimStart('\')
            $baseFile = Join-Path $baseRoot $baseRelative
            if (-not (Test-Path -LiteralPath $baseFile)) {
                throw "Base VI was not in ${BaseRef}: $($file.BasePath)"
            }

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
    Remove-BaseRefWorktree -Destination $baseRoot
    if (Test-Path -LiteralPath $scratch) {
        Remove-Item -LiteralPath $scratch -Recurse -Force -ErrorAction SilentlyContinue
    }
}
