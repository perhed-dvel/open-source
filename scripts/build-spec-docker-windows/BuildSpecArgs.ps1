function Get-SetBuildVersionArguments {
    param(
        [Parameter(Mandatory)][string]$LabVIEWPath,
        [Parameter(Mandatory)][string]$VIPath,
        [string]$ProjectPath = '',
        [string]$BuildSpecName = '',
        [string]$TargetName = '',
        [string]$Version = '',
        [int]$PortNumber = 3363
    )

    # Empty strings are passed as "" so the helper VI still receives four arguments.
    $projectArg = if ($ProjectPath) { $ProjectPath } else { '""' }
    $buildSpecArg = if ($BuildSpecName) { $BuildSpecName } else { '""' }
    $targetArg = if ($TargetName) { $TargetName } else { '""' }
    $versionArg = if ($Version) { $Version } else { '""' }
    $cli = @(
        '-OperationName', 'RunVI',
        '-LabVIEWPath', $LabVIEWPath,
        '-VIPath', $VIPath,
        $projectArg, $buildSpecArg, $targetArg, $versionArg,
        '-PortNumber', "$PortNumber",
        '-Headless'
    )
    return ,$cli
}

function Get-ExecuteBuildSpecArguments {
    param(
        [Parameter(Mandatory)][string]$LabVIEWPath,
        [Parameter(Mandatory)][string]$ProjectPath,
        [string]$TargetName = '',
        [string]$BuildSpecName = '',
        [int]$PortNumber = 3363
    )

    $cli = @(
        '-OperationName', 'ExecuteBuildSpec',
        '-LabVIEWPath', $LabVIEWPath,
        '-ProjectPath', $ProjectPath
    )
    if (-not [string]::IsNullOrWhiteSpace($TargetName)) {
        $cli += '-TargetName', $TargetName
    }
    if (-not [string]::IsNullOrWhiteSpace($BuildSpecName)) {
        $cli += '-BuildSpecName', $BuildSpecName
    }
    $cli += '-PortNumber', "$PortNumber", '-Headless'
    return ,$cli
}
