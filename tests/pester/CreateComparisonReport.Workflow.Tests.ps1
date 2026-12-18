#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'CreateComparisonReport.Workflow' {
    $meta = @{
        requirement = 'REQ-048'
        Owner       = 'NI'
        Evidence    = 'tests/pester/CreateComparisonReport.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'list-changed-files' 'ChangedFilesArgs.ps1')
        . (Join-Path $repoRoot 'scripts' 'create-comparison-report' 'ComparisonReportArgs.ps1')
    }

    It 'validates action.yml exists [REQ-048]' -Tag 'REQ-048' {
        Test-Path (Join-Path $repoRoot 'create-comparison-report' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-048]' -Tag 'REQ-048' {
        Test-Path (Join-Path $repoRoot 'scripts' 'create-comparison-report' 'CreateComparisonReport.ps1') | Should -Be $true
    }

    It 'validates inner script exists [REQ-048]' -Tag 'REQ-048' {
        Test-Path (Join-Path $repoRoot 'scripts' 'create-comparison-report' 'compare-vis.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-048]' -Tag 'REQ-048' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'create-comparison-report' `
            -ArgsJson '{"MinimumSupportedLVVersion":"2026","SupportedBitness":"64","BaseRef":"origin/develop"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with all parameters [REQ-048]' -Tag 'REQ-048' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'create-comparison-report' `
            -ArgsJson '{"MinimumSupportedLVVersion":"2026","SupportedBitness":"32","BaseRef":"origin/main","ReportDirectory":"reports","ReportType":"HTML","FailOnDifference":true,"DockerImage":"nationalinstruments/labview","ImageTag":"2026q3-windows","SkipPullIfPresent":true}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'selects changed LabVIEW files from git name-status [REQ-048]' -Tag 'REQ-048' {
        $lines = @(
            "M`tsrc/Foo.vi",
            "A`tsrc/New.ctl",
            "D`tsrc/Old.vit",
            "R100`tsrc/OldName.vi`tsrc/NewName.vi",
            "M`tREADME.md"
        )
        $groups = Get-ChangedFilesFromNameStatus -NameStatusLines $lines -Extensions @('.vi', '.ctl', '.vit')
        @($groups.Modified).Count | Should -Be 2
        $groups.Modified[0].Path | Should -Be 'src/Foo.vi'
        $groups.Modified[1].Path | Should -Be 'src/NewName.vi'
        $groups.Modified[1].BasePath | Should -Be 'src/OldName.vi'
        $groups.Added | Should -Be 'src/New.ctl'
        $groups.Deleted | Should -Be 'src/Old.vit'
    }

    It 'builds CreateComparisonReport LabVIEWCLI arguments [REQ-048]' -Tag 'REQ-048' {
        $cli = Get-CreateComparisonReportArguments `
            -LabVIEWPath 'C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe' `
            -Vi1 'C:\workspace\.vi-compare\base\src\Foo.vi' `
            -Vi2 'C:\workspace\src\Foo.vi' `
            -ReportPath 'C:\workspace\comparison-reports\src_Foo.html'
        ($cli -join ' ') | Should -Match '-OperationName CreateComparisonReport'
        $cli | Should -Contain '-vi1'
        $cli | Should -Contain '-d'
        $cli | Should -Contain '-o'
        $cli | Should -Contain '-c'
        $cli[-1] | Should -Be '-Headless'
        Get-ComparisonReportFileName -RelativePath 'src/Foo.vi' | Should -Be 'src_Foo.html'
    }

    It 'detects differences in a comparison report [REQ-048]' -Tag 'REQ-048' {
        Test-ComparisonReportHasDifferences -Content 'Number of differences: 0' | Should -Be $false
        Test-ComparisonReportHasDifferences -Content 'Number of differences: 2' | Should -Be $true
        Test-ComparisonReportHasDifferences -Content 'No differences were found' | Should -Be $false
    }
}
