function Get-RunViAnalyzerLabVIEWCliArguments {
    param(
        [Parameter(Mandatory)][string]$LabVIEWPath,
        [Parameter(Mandatory)][string]$ConfigPath,
        [Parameter(Mandatory)][string]$ReportPath,
        [string]$ReportSaveType = 'HTML'
    )

    $cli = @(
        '-OperationName', 'RunVIAnalyzer',
        '-ConfigPath', $ConfigPath,
        '-ReportPath', $ReportPath,
        '-ReportSaveType', $ReportSaveType,
        '-LabVIEWPath', $LabVIEWPath,
        '-Headless'
    )
    return ,$cli
}
