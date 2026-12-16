# Runs inside the Windows LabVIEW container under Windows PowerShell 5.1.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$LabVIEWVersion,

    [Parameter(Mandatory = $true)]
    [string]$TestsFile,

    [Parameter(Mandatory = $true)]
    [string]$ReportPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'CarayaArgs.ps1')

function Format-CarayaProcessArguments {
    param([string[]]$Arguments)
    $quoted = @()
    $previous = ''
    foreach ($arg in $Arguments) {
        $quote = $previous -eq '--lv-ver' -or $arg.Contains(' ') -or $arg.Contains('"') -or $arg.Contains('\') -or $arg.Contains('.')
        if ($quote) {
            $quoted += '"' + $arg.Replace('"', '\"') + '"'
        }
        else {
            $quoted += $arg
        }
        $previous = $arg
    }
    return ($quoted -join ' ')
}

function Stop-CarayaLabVIEW {
    Get-Process -Name LabVIEW -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

$tempReports = @()
try {
    $mergedReportDirectory = Split-Path -Parent $ReportPath
    if ($mergedReportDirectory -and -not (Test-Path -LiteralPath $mergedReportDirectory)) {
        New-Item -Path $mergedReportDirectory -ItemType Directory -Force | Out-Null
    }

    # Relative -x names are resolved from this directory, which is C:\scripts in the container.
    $reportDirectory = $PSScriptRoot
    $vis = @(Get-Content -LiteralPath $TestsFile)
    $index = 0
    foreach ($line in $vis) {
        $vi = $line.Trim()
        if (-not $vi) { continue }
        $reportName = "caraya-{0}.xml" -f $index
        $tempReport = Join-Path $reportDirectory $reportName
        if (Test-Path -LiteralPath $tempReport) {
            Remove-Item -LiteralPath $tempReport -Force
        }
        Write-Host "=== Running test: $vi ==="
        $cliArgs = Get-CarayaCliArguments -LabVIEWVersion $LabVIEWVersion -TestViPath $vi -ReportPath $reportName
        Write-Host ("Executing: g-cli {0}" -f (Format-CarayaProcessArguments -Arguments $cliArgs))
        Push-Location -LiteralPath $reportDirectory
        try {
            & g-cli @cliArgs
            $exitCode = $LASTEXITCODE
        }
        finally {
            Pop-Location
            Stop-CarayaLabVIEW
        }
        if ($exitCode -ne 0) {
            throw "Caraya failed for $vi (exit code: $exitCode)"
        }
        if (-not (Test-Path -LiteralPath $tempReport)) {
            throw "Caraya did not write a JUnit report for $vi"
        }
        $tempReports += $tempReport
        $index++
    }
    if ($tempReports.Count -eq 0) {
        throw 'No Caraya tests were run.'
    }
    Merge-CarayaJUnitReports -ReportPaths $tempReports -DestinationPath $ReportPath
    if (Test-CarayaJUnitFailed -ReportPath $ReportPath) {
        Write-Host "Caraya reported failing tests in $ReportPath"
        exit 2
    }
    Write-Host "Caraya JUnit report: $ReportPath"
    exit 0
}
catch {
    Write-Error "RunCarayaTests failed: $_"
    exit 1
}
finally {
    Stop-CarayaLabVIEW
}
