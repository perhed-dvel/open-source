function Get-MassCompileLabVIEWCliArguments {
    param(
        [Parameter(Mandatory)][string]$LabVIEWPath,
        [Parameter(Mandatory)][string]$DirectoryToCompile,
        [string]$MassCompileLogFile = '',
        [int]$NumOfVIsToCache = -1
    )

    $cli = @(
        '-OperationName', 'MassCompile',
        '-DirectoryToCompile', $DirectoryToCompile,
        '-LabVIEWPath', $LabVIEWPath
    )
    if (-not [string]::IsNullOrWhiteSpace($MassCompileLogFile)) {
        $cli += @('-MassCompileLogFile', $MassCompileLogFile)
    }
    if ($NumOfVIsToCache -ge 0) {
        $cli += @('-NumOfVIsToCache', "$NumOfVIsToCache")
    }
    $cli += '-Headless'
    return ,$cli
}
