# Shared host-side helpers for LabVIEWCLI actions that follow
# scripts/build-spec-docker-windows/BuildSpecDockerWindows.ps1.
# LabVIEWCLI is on PATH inside the Windows container. These helpers never
# look for a LabVIEW install on the host.

function Get-ContainerLabVIEWExecutable {
    param(
        [Parameter(Mandatory)][string]$Version,
        [Parameter(Mandatory)][string]$Bitness
    )
    if ($Bitness -eq '32') {
        return "C:\Program Files (x86)\National Instruments\LabVIEW $Version\LabVIEW.exe"
    }
    return "C:\Program Files\National Instruments\LabVIEW $Version\LabVIEW.exe"
}

function ConvertTo-ContainerWorkspacePath {
    param(
        [Parameter(Mandatory)][string]$RelativePath
    )
    if ([System.IO.Path]::IsPathRooted($RelativePath)) {
        throw "Path must be relative to the workspace: $RelativePath"
    }
    $trimmed = $RelativePath.Trim()
    if ($trimmed -eq '' -or $trimmed -eq '.') {
        return 'C:\workspace'
    }
    $normalized = ($trimmed -replace '/', '\').TrimStart('\')
    return "C:\workspace\$normalized"
}

function ConvertTo-QuotedContainerArgument {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Value
    )
    # Pass the value unchanged. pwsh 7.3+ sends each splatted argument to
    # docker.exe as its own argv element (spaces stay in that element), and
    # Docker re-quotes the container command line. Quote characters embedded
    # in the value become part of the powershell -File parameter.
    return @("-$Name", $Value)
}

function Add-ActionStepSummary {
    param(
        [Parameter(Mandatory)][string]$Markdown
    )
    Write-Information $Markdown -InformationAction Continue
    if ($env:GITHUB_STEP_SUMMARY) {
        Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value "`n$Markdown`n" -Encoding utf8
    }
}

function Resolve-WindowsContainerImage {
    param(
        [Parameter(Mandatory)][string]$DockerImage,
        [Parameter(Mandatory)][string]$ImageTag,
        [switch]$SkipPullIfPresent
    )

    $fullImage = "${DockerImage}:${ImageTag}"
    Write-Information "Docker Image: $fullImage" -InformationAction Continue
    $imagePresent = $false
    if ($SkipPullIfPresent) {
        docker image inspect $fullImage --format '{{.Id}}' *>$null
        $imagePresent = ($LASTEXITCODE -eq 0)
    }
    if ($imagePresent) {
        Write-Information "Image $fullImage is already present. Skipping pull." -InformationAction Continue
    } else {
        Write-Information "Pulling Docker image..." -InformationAction Continue
        docker pull $fullImage *>&1 | ForEach-Object { Write-Information $_ -InformationAction Continue }
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to pull Docker image (exit code: $LASTEXITCODE)"
        }
    }
    return $fullImage
}

function Invoke-WindowsContainerScript {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$DockerImage,
        [Parameter(Mandatory)][string]$ImageTag,
        [Parameter(Mandatory)][string]$InnerScriptDirectory,
        [Parameter(Mandatory)][string]$InnerScriptName,
        [Parameter(Mandatory)][string[]]$ArgumentList,
        [string]$Workspace,
        [switch]$SkipPullIfPresent
    )

    if (-not $Workspace) {
        $Workspace = (Get-Location).Path
    }

    $fullImage = Resolve-WindowsContainerImage -DockerImage $DockerImage -ImageTag $ImageTag -SkipPullIfPresent:$SkipPullIfPresent

    $tempDir = Join-Path $env:TEMP "labview-cli-$(New-Guid)"
    New-Item -Path $tempDir -ItemType Directory -Force | Out-Null
    try {
        Copy-Item -Path (Join-Path $InnerScriptDirectory '*') -Destination $tempDir -Force
        $containerScript = "C:\scripts\$InnerScriptName"
        Write-Information "Executing $InnerScriptName in Windows Docker container..." -InformationAction Continue

        docker run --rm `
            -v "${Workspace}:C:\workspace" `
            -v "${tempDir}:C:\scripts" `
            $fullImage `
            powershell -NoProfile -File $containerScript @ArgumentList `
            *>&1 | ForEach-Object { Write-Information $_ -InformationAction Continue }

        $exitCode = $LASTEXITCODE
        if ($exitCode -ne 0) {
            throw "Container script failed with exit code $exitCode"
        }
    }
    finally {
        if (Test-Path $tempDir) {
            Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
