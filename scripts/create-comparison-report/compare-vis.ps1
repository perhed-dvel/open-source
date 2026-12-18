# Runs inside the Windows LabVIEW container. LabVIEWCLI is on PATH.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ManifestPath,

    [Parameter(Mandatory = $true)]
    [string]$ResultsPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot\ComparisonReportArgs.ps1"

$items = @(Get-Content -Raw -Path $ManifestPath | ConvertFrom-Json)
$results = @()
foreach ($item in $items) {
    $cliArgs = Get-CreateComparisonReportArguments `
        -LabVIEWPath $item.LabVIEWPath `
        -Vi1 $item.Vi1 `
        -Vi2 $item.Vi2 `
        -ReportPath $item.ReportPath `
        -ReportType $item.ReportType
    Write-Host "Executing: LabVIEWCLI $($cliArgs -join ' ')"
    & LabVIEWCLI @cliArgs
    $code = $LASTEXITCODE
    if (-not $code) { $code = 0 }
    $results += [pscustomobject]@{
        RelativePath = $item.RelativePath
        ExitCode     = $code
        HostReport   = $item.HostReport
    }
}

$json = if ($results.Count -eq 1) {
    '[' + ($results | ConvertTo-Json -Compress) + ']'
} else {
    $results | ConvertTo-Json -Compress
}
[System.IO.File]::WriteAllText($ResultsPath, $json)
exit 0
