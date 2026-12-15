<#
.SYNOPSIS
    Zip a workspace folder recursively.

.NOTES
    [REQ-051] Zip a folder relative to the workspace into a relative or absolute destination.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDirectory,

    [Parameter(Mandatory = $true)]
    [string]$DestinationPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'ZipFolderArgs.ps1')

try {
    $zipPath = Compress-WorkspaceFolder -SourceDirectory $SourceDirectory -DestinationPath $DestinationPath
    Write-Information "Created $zipPath" -InformationAction Continue
    exit 0
}
catch {
    Write-Error "ZipFolder failed: $_"
    exit 1
}
