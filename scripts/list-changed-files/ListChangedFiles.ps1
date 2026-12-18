<#
.SYNOPSIS
    List files changed between a base ref and HEAD.

.NOTES
    [REQ-053] Return added, modified, and deleted files, with an optional extension filter.
    Also return libraries whose own file or a listed member changed.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BaseRef,

    [Parameter(Mandatory = $false)]
    [string]$Extensions = '',

    [Parameter(Mandatory = $false)]
    [switch]$IncludeParentLvlibs
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'ChangedFilesArgs.ps1')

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
    $nameStatus = Get-GitNameStatusSinceRef -BaseRef $BaseRef
    # Direct assignment. @() stores the returned extension array as one entry.
    $extensionList = Get-ChangedFileExtensionList -Extensions $Extensions
    $groups = Get-ChangedFilesFromNameStatus -NameStatusLines $nameStatus -Extensions $extensionList
    $allGroups = Get-ChangedFilesFromNameStatus -NameStatusLines $nameStatus
    $files = @($groups.Files)
    foreach ($file in $files) {
        Write-Information "File: $file" -InformationAction Continue
    }
    $lvlibs = @(Get-AffectedLvlibs `
        -Workspace (Get-Location).Path `
        -ChangedPaths (Get-LvlibChangedPaths -Groups $allGroups) `
        -IncludeParentLvlibs:$IncludeParentLvlibs)
    foreach ($library in $lvlibs) {
        Write-Information "Library: $library" -InformationAction Continue
    }
    Write-Information ("{0} changed file(s), {1} library(ies)." -f $files.Count, $lvlibs.Count) -InformationAction Continue

    if ($env:GITHUB_OUTPUT) {
        Add-GitHubMultilineOutput -Name 'files' -Lines $files
        Add-GitHubMultilineOutput -Name 'added' -Lines @($groups.Added)
        $modifiedLines = @()
        foreach ($item in @($groups.Modified)) {
            if ($null -eq $item) { continue }
            $modifiedLines += ($item.Path + "`t" + $item.BasePath)
        }
        Add-GitHubMultilineOutput -Name 'modified' -Lines $modifiedLines
        Add-GitHubMultilineOutput -Name 'deleted' -Lines @($groups.Deleted)
        Add-GitHubMultilineOutput -Name 'lvlibs' -Lines $lvlibs
        [System.IO.File]::AppendAllText($env:GITHUB_OUTPUT, "count=$($files.Count)`n")
    }

    exit 0
}
catch {
    Write-Error "ListChangedFiles failed: $_"
    exit 1
}
