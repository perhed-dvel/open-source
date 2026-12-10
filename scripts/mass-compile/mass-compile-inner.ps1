# Runs inside the Windows LabVIEW container. LabVIEWCLI is on PATH.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$LabVIEWPath,

    [Parameter(Mandatory = $true)]
    [string]$DirectoryToCompile,

    [Parameter(Mandatory = $false)]
    [string]$MassCompileLogFile = '',

    [Parameter(Mandatory = $false)]
    [int]$NumOfVIsToCache = -1
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot\MassCompileArgs.ps1"

$cliArgs = Get-MassCompileLabVIEWCliArguments `
    -LabVIEWPath $LabVIEWPath `
    -DirectoryToCompile $DirectoryToCompile `
    -MassCompileLogFile $MassCompileLogFile `
    -NumOfVIsToCache $NumOfVIsToCache

Write-Host "Executing: LabVIEWCLI $($cliArgs -join ' ')"
& LabVIEWCLI @cliArgs
exit $LASTEXITCODE
