function Get-BuildSpecProjectList {
    param(
        [Parameter(Mandatory)][string]$ProjectPaths
    )

    # Each line is one project_path, the same Windows path string build-spec-docker-windows receives.
    $items = @(
        $ProjectPaths -split '\r?\n' |
            ForEach-Object { $_.Trim() } |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    )
    if ($items.Count -eq 0) {
        throw 'At least one LabVIEW project path is required.'
    }
    return ,$items
}

function Get-BuildSpecAllArgumentList {
    param(
        [Parameter(Mandatory)][string]$ScriptPath,
        [Parameter(Mandatory)][string]$ProjectPath,
        [Parameter(Mandatory)][string]$MinimumSupportedLVVersion,
        [Parameter(Mandatory)][string]$SupportedBitness,
        [string]$TargetName = '',
        [int]$Major = -1,
        [int]$Minor = -1,
        [int]$Patch = -1,
        [int]$Build = -1,
        [string]$Commit = '',
        [string]$DockerImage = 'nationalinstruments/labview',
        [string]$ImageTag = '2026q1-windows',
        [switch]$SkipPullIfPresent
    )

    # BuildSpecName is omitted so ExecuteBuildSpec builds every specification.
    # A set version is passed unchanged, so every specification receives it.
    $cli = @(
        '-NoProfile', '-File', $ScriptPath,
        '-MinimumSupportedLVVersion', $MinimumSupportedLVVersion,
        '-SupportedBitness', $SupportedBitness,
        '-ProjectPath', $ProjectPath,
        '-DockerImage', $DockerImage,
        '-ImageTag', $ImageTag
    )
    if (-not [string]::IsNullOrWhiteSpace($TargetName)) {
        $cli += '-TargetName', $TargetName
    }
    $hasVersion = ($Major -ge 0) -and ($Minor -ge 0) -and ($Patch -ge 0) -and ($Build -ge 0)
    if ($hasVersion) {
        $cli += '-Major', "$Major", '-Minor', "$Minor", '-Patch', "$Patch", '-Build', "$Build"
    }
    if (-not [string]::IsNullOrWhiteSpace($Commit)) {
        $cli += '-Commit', $Commit
    }
    if ($SkipPullIfPresent) {
        $cli += '-SkipPullIfPresent'
    }
    return ,$cli
}
