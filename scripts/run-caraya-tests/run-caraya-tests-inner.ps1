# Runs inside the Windows LabVIEW container under Windows PowerShell 5.1.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$LabVIEWPath,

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
    foreach ($arg in $Arguments) {
        if ($arg.Contains(' ') -or $arg.Contains('"')) {
            $quoted += '"' + $arg.Replace('"', '\"') + '"'
        }
        else {
            $quoted += $arg
        }
    }
    return ($quoted -join ' ')
}

function Stop-CarayaLabVIEW {
    Get-Process -Name LabVIEW -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

$tempReports = @()
try {
    $cliVi = Get-CarayaCliViPath -LabVIEWPath $LabVIEWPath
    if (-not (Test-Path -LiteralPath $cliVi)) {
        throw "The image does not contain Caraya: $cliVi"
    }
    $reportDirectory = Split-Path -Parent $ReportPath
    if ($reportDirectory -and -not (Test-Path -LiteralPath $reportDirectory)) {
        New-Item -Path $reportDirectory -ItemType Directory -Force | Out-Null
    }

    $vis = @(Get-Content -LiteralPath $TestsFile)
    $index = 0
    foreach ($line in $vis) {
        $vi = $line.Trim()
        if (-not $vi) { continue }
        $tempReport = Join-Path $env:TEMP ("caraya-{0}.xml" -f $index)
        if (Test-Path -LiteralPath $tempReport) {
            Remove-Item -LiteralPath $tempReport -Force
        }
        $cliArgs = Get-CarayaCliArguments -LabVIEWPath $LabVIEWPath -TestViPath $vi -ReportPath $tempReport
        Write-Host ("Executing: {0} {1}" -f $LabVIEWPath, (Format-CarayaProcessArguments -Arguments $cliArgs))
        $process = Start-Process -FilePath $LabVIEWPath -ArgumentList (Format-CarayaProcessArguments -Arguments $cliArgs) -Wait -PassThru -WindowStyle Hidden
        Stop-CarayaLabVIEW
        if ($null -eq $process -or $process.ExitCode -ne 0) {
            $exitCode = 1
            if ($null -ne $process) { $exitCode = $process.ExitCode }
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
