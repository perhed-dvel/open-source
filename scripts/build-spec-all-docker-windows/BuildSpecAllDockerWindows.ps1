<#
.SYNOPSIS
    Build every specification in each listed LabVIEW project inside a Windows container.

.NOTES
    [REQ-049] Build every specification in each listed project by calling the Windows Docker build.
    When major, minor, patch, and build are set, every specification in every project gets that version.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPaths,

    [Parameter(Mandatory = $true)]
    [string]$MinimumSupportedLVVersion,

    [Parameter(Mandatory = $true)]
    [string]$SupportedBitness,

    [Parameter(Mandatory = $false)]
    [string]$TargetName = '',

    [Parameter(Mandatory = $false)]
    [int]$Major = -1,

    [Parameter(Mandatory = $false)]
    [int]$Minor = -1,

    [Parameter(Mandatory = $false)]
    [int]$Patch = -1,

    [Parameter(Mandatory = $false)]
    [int]$Build = -1,

    [Parameter(Mandatory = $false)]
    [string]$Commit = '',

    [Parameter(Mandatory = $false)]
    [string]$DockerImage = 'nationalinstruments/labview',

    [Parameter(Mandatory = $false)]
    [string]$ImageTag = '2026q1-windows',

    [Parameter(Mandatory = $false)]
    [switch]$SkipPullIfPresent
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'BuildSpecAllArgs.ps1')

try {
    # Get-BuildSpecProjectList already returns the path array as one object.
    # Wrapping it in @() nests that array, so every path is passed as a single ProjectPath.
    $projectList = Get-BuildSpecProjectList -ProjectPaths $ProjectPaths
    $buildScript = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..' 'build-spec-docker-windows' 'BuildSpecDockerWindows.ps1'))
    if (-not (Test-Path $buildScript)) {
        throw "Build script not found: $buildScript"
    }

    $hasVersion = ($Major -ge 0) -and ($Minor -ge 0) -and ($Patch -ge 0) -and ($Build -ge 0)
    if ($hasVersion) {
        Write-Information "Version ${Major}.${Minor}.${Patch}.${Build} applies to every specification in every project." -InformationAction Continue
    } else {
        Write-Information 'Version setting skipped. Each specification keeps its stored version.' -InformationAction Continue
    }

    $pwsh = (Get-Process -Id $PID).Path
    for ($index = 0; $index -lt $projectList.Count; $index++) {
        $project = $projectList[$index]
        $skipPull = $SkipPullIfPresent -or ($index -gt 0)
        Write-Information "Building all specifications in $project ($($index + 1) of $($projectList.Count))" -InformationAction Continue

        $argumentList = Get-BuildSpecAllArgumentList `
            -ScriptPath $buildScript `
            -ProjectPath $project `
            -MinimumSupportedLVVersion $MinimumSupportedLVVersion `
            -SupportedBitness $SupportedBitness `
            -TargetName $TargetName `
            -Major $Major `
            -Minor $Minor `
            -Patch $Patch `
            -Build $Build `
            -Commit $Commit `
            -DockerImage $DockerImage `
            -ImageTag $ImageTag `
            -SkipPullIfPresent:$skipPull

        & $pwsh @argumentList
        if ($LASTEXITCODE -ne 0) {
            throw "Build failed for $project (exit code: $LASTEXITCODE)"
        }
    }

    Write-Information 'All project builds succeeded' -InformationAction Continue
    exit 0
}
catch {
    Write-Error "BuildSpecAllDockerWindows failed: $_"
    exit 1
}
