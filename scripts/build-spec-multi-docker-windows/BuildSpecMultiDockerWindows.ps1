<#
.SYNOPSIS
    Build every listed project in one Windows container and one LabVIEW process.

.NOTES
    [REQ-050] One Windows container and one LabVIEW process build every specification in each listed project.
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

. (Join-Path $PSScriptRoot '..' 'labview-cli-docker' 'WindowsContainer.ps1')
. (Join-Path $PSScriptRoot '..' 'build-spec-all-docker-windows' 'BuildSpecAllArgs.ps1')

$tempDir = $null
try {
    $projectList = Get-BuildSpecProjectList -ProjectPaths $ProjectPaths
    $hasVersion = ($Major -ge 0) -and ($Minor -ge 0) -and ($Patch -ge 0) -and ($Build -ge 0)
    $versionString = ''
    if ($hasVersion) {
        $versionString = "$Major.$Minor.$Patch.$Build"
        Write-Information "Version $versionString applies to every specification in every project." -InformationAction Continue
    } else {
        Write-Information 'Version setting skipped. Each specification keeps its stored version.' -InformationAction Continue
    }
    if ($Commit) {
        Write-Information "Commit: $Commit" -InformationAction Continue
    }

    $fullImage = Resolve-WindowsContainerImage -DockerImage $DockerImage -ImageTag $ImageTag -SkipPullIfPresent:$SkipPullIfPresent

    $buildScriptDir = Join-Path $PSScriptRoot '..' 'build-spec-docker-windows'
    $buildScript = Join-Path $buildScriptDir 'build-spec.ps1'
    $argsScript = Join-Path $buildScriptDir 'BuildSpecArgs.ps1'
    $multiScript = Join-Path $PSScriptRoot 'build-spec-multi.ps1'
    foreach ($requiredScript in @($buildScript, $argsScript, $multiScript)) {
        if (-not (Test-Path $requiredScript)) {
            throw "Build script not found: $requiredScript"
        }
    }

    # $PSScriptRoot is scripts/build-spec-multi-docker-windows, so the repo root is two levels up.
    $actionRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    $helperDir = Join-Path $actionRoot 'scripts' 'build-spec-helpers'
    if (-not (Test-Path $helperDir)) {
        throw "Helper VI directory not found: $helperDir"
    }

    $tempDir = Join-Path $env:TEMP "docker-build-multi-$(New-Guid)"
    New-Item -Path $tempDir -ItemType Directory -Force | Out-Null
    Copy-Item -Path $buildScript -Destination (Join-Path $tempDir 'build-spec.ps1') -Force
    Copy-Item -Path $argsScript -Destination (Join-Path $tempDir 'BuildSpecArgs.ps1') -Force
    Copy-Item -Path $multiScript -Destination (Join-Path $tempDir 'build-spec-multi.ps1') -Force
    $projectFile = Join-Path $tempDir 'projects.txt'
    Set-Content -Path $projectFile -Value $projectList -Encoding unicode

    $labviewPath = if ($SupportedBitness -eq '32') {
        "C:\Program Files (x86)\National Instruments\LabVIEW $MinimumSupportedLVVersion\LabVIEW.exe"
    } else {
        "C:\Program Files\National Instruments\LabVIEW $MinimumSupportedLVVersion\LabVIEW.exe"
    }

    $scriptArgs = @(
        '-LabVIEWPath', $labviewPath,
        '-ProjectsFile', 'C:\scripts\projects.txt'
    )
    if (-not [string]::IsNullOrWhiteSpace($TargetName)) {
        $scriptArgs += '-TargetName', $TargetName
    }
    if ($hasVersion) {
        $scriptArgs += '-Version', $versionString
    }

    Write-Information 'Executing all project builds in one Windows Docker container...' -InformationAction Continue
    docker run --rm `
        -v "${PWD}:C:\workspace" `
        -v "${actionRoot}:C:\actions" `
        -v "${tempDir}:C:\scripts" `
        $fullImage `
        powershell -NoProfile -File 'C:\scripts\build-spec-multi.ps1' @scriptArgs `
        *>&1 | ForEach-Object { Write-Information $_ -InformationAction Continue }

    $buildExitCode = $LASTEXITCODE
    if ($buildExitCode -ne 0) {
        throw "Container build failed with exit code $buildExitCode"
    }
    Write-Information 'All project builds succeeded' -InformationAction Continue
    exit 0
}
catch {
    Write-Error "BuildSpecMultiDockerWindows failed: $_"
    exit 1
}
finally {
    if ($tempDir -and (Test-Path $tempDir)) {
        Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
