<#
.SYNOPSIS
    List files under a directory.

.NOTES
    [REQ-054] Return files under a directory, recursively, with an optional extension filter.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Directory,

    [Parameter(Mandatory = $false)]
    [string]$Extensions = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'ListedFilesArgs.ps1')

function Add-GitHubMultilineOutput {
    param(
        [Parameter(Mandatory)][string]$Name,
        [AllowEmptyCollection()]
        [string[]]$Lines
    )

    $values = @($Lines | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $delimiter = 'EOF' + [guid]::NewGuid().ToString('N')
    $body = ''
    if ($values.Count -gt 0) {
        $body = ($values -join "`n") + "`n"
    }
    [System.IO.File]::AppendAllText($env:GITHUB_OUTPUT, "$Name<<$delimiter`n$body$delimiter`n")
}

try {
    $files = @(Get-ListedFiles -Workspace (Get-Location).Path -Directory $Directory -Extensions $Extensions)
    foreach ($file in $files) {
        Write-Information "File: $file" -InformationAction Continue
    }
    Write-Information ("{0} file(s)." -f $files.Count) -InformationAction Continue

    if ($env:GITHUB_OUTPUT) {
        Add-GitHubMultilineOutput -Name 'files' -Lines $files
        [System.IO.File]::AppendAllText($env:GITHUB_OUTPUT, "count=$($files.Count)`n")
    }

    exit 0
}
catch {
    Write-Error "ListFiles failed: $_"
    exit 1
}
