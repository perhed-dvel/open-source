# Runs inside the Windows LabVIEW container. LabVIEWCLI is on PATH.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$LabVIEWPath,

    [Parameter(Mandatory = $true)]
    [string]$ConfigPath,

    [Parameter(Mandatory = $true)]
    [string]$ReportPath,

    [Parameter(Mandatory = $false)]
    [string]$ReportSaveType = 'HTML'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot\ViAnalyzerArgs.ps1"

$reportDirectory = Split-Path -Parent $ReportPath
if ($reportDirectory -and -not (Test-Path $reportDirectory)) {
    New-Item -Path $reportDirectory -ItemType Directory -Force | Out-Null
}

$cliArgs = Get-RunViAnalyzerLabVIEWCliArguments `
    -LabVIEWPath $LabVIEWPath `
    -ConfigPath $ConfigPath `
    -ReportPath $ReportPath `
    -ReportSaveType $ReportSaveType

Write-Host "Executing: LabVIEWCLI $($cliArgs -join ' ')"
& LabVIEWCLI @cliArgs
exit $LASTEXITCODE
