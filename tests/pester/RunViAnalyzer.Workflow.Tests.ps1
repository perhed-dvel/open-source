#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'RunViAnalyzer.Workflow' {
    $meta = @{
        requirement = 'REQ-047'
        Owner       = 'NI'
        Evidence    = 'tests/pester/RunViAnalyzer.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'run-vi-analyzer' 'ViAnalyzerArgs.ps1')
        . (Join-Path $repoRoot 'scripts' 'run-vi-analyzer' 'ParseViaReport.ps1')
    }

    It 'validates action.yml exists [REQ-047]' -Tag 'REQ-047' {
        Test-Path (Join-Path $repoRoot 'run-vi-analyzer' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-047]' -Tag 'REQ-047' {
        Test-Path (Join-Path $repoRoot 'scripts' 'run-vi-analyzer' 'RunViAnalyzer.ps1') | Should -Be $true
    }

    It 'validates inner script exists [REQ-047]' -Tag 'REQ-047' {
        Test-Path (Join-Path $repoRoot 'scripts' 'run-vi-analyzer' 'run-vi-analyzer-inner.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-047]' -Tag 'REQ-047' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'run-vi-analyzer' `
            -ArgsJson '{"MinimumSupportedLVVersion":"2026","SupportedBitness":"64","ConfigPath":".github/via.viancfg"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with all parameters [REQ-047]' -Tag 'REQ-047' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'run-vi-analyzer' `
            -ArgsJson '{"MinimumSupportedLVVersion":"2026","SupportedBitness":"64","ConfigPath":".github/via.viancfg","ReportPath":"reports/via.htm","DockerImage":"nationalinstruments/labview","ImageTag":"2026q3-windows","SkipPullIfPresent":true}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'builds RunVIAnalyzer LabVIEWCLI arguments [REQ-047]' -Tag 'REQ-047' {
        $cli = Get-RunViAnalyzerLabVIEWCliArguments `
            -LabVIEWPath 'C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe' `
            -ConfigPath 'C:\workspace\.github\via.viancfg' `
            -ReportPath 'C:\workspace\vi-analyzer-report.htm'
        ($cli -join ' ') | Should -Match '-OperationName RunVIAnalyzer'
        ($cli -join ' ') | Should -Match '-ReportSaveType HTML'
        $cli[-1] | Should -Be '-Headless'
    }

    It 'summarizes a VI Analyzer HTML report [REQ-047]' -Tag 'REQ-047' {
        $html = @'
<table><tr><td>VIs Analyzed</td><td>2</td></tr>
<tr><td>Total Tests Run</td><td>10</td></tr>
<tr><td>Passed Tests</td><td>9</td></tr>
<tr><td>Failed Tests</td><td>1</td></tr>
<tr><td>Skipped Tests</td><td>0</td></tr>
<tr><td>VI not loadable</td><td>0</td></tr></table>
<a name="fail">Failed Tests</a>
<b>Foo.vi</b>
<tr><td>Panel Size</td><td>Outside the bounds</td></tr>
<a name="err">Testing Errors</a>
'@
        $markdown = Get-ViaReportMarkdown -Html $html
        $markdown | Should -Match 'VIs analyzed'
        $markdown | Should -Match '\| Failed \| 1 \|'
        $markdown | Should -Match 'Foo\.vi'
        $markdown | Should -Match 'Panel Size'
    }
}
