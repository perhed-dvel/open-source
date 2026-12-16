#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'RunCarayaTests.Workflow' {
    $meta = @{
        requirement = 'REQ-052'
        Owner       = 'NI'
        Evidence    = 'tests/pester/RunCarayaTests.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'run-caraya-tests' 'CarayaArgs.ps1')
    }

    It 'validates action.yml exists [REQ-052]' -Tag 'REQ-052' {
        Test-Path (Join-Path $repoRoot 'run-caraya-tests' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-052]' -Tag 'REQ-052' {
        Test-Path (Join-Path $repoRoot 'scripts' 'run-caraya-tests' 'RunCarayaTests.ps1') | Should -Be $true
        Test-Path (Join-Path $repoRoot 'scripts' 'run-caraya-tests' 'run-caraya-tests-inner.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-052]' -Tag 'REQ-052' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'run-caraya-tests' `
            -ArgsJson '{"TestPaths":"Source\\ModuleA\\Tests","MinimumSupportedLVVersion":"2026","SupportedBitness":"64"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with all parameters [REQ-052]' -Tag 'REQ-052' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'run-caraya-tests' `
            -ArgsJson '{"TestPaths":"Source\\ModuleA\\Tests\nSource\\ModuleB\\Tests\\OneTest.vi","MinimumSupportedLVVersion":"2026","SupportedBitness":"64","ReportPath":"caraya-junit.xml","DockerImage":"nationalinstruments/labview","ImageTag":"2026q3-windows","SkipPullIfPresent":true}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'builds the g-cli caraya command [REQ-052]' -Tag 'REQ-052' {
        $cli = Get-CarayaCliArguments `
            -LabVIEWVersion '2026' `
            -TestViPath 'C:\workspace\DQMH_Example\Unit Tests\Acquisition - Apply Calibration.vi' `
            -ReportPath 'caraya-0.xml'
        ($cli -join ' ') | Should -Be '--lv-ver 2026 -- caraya -- -s C:\workspace\DQMH_Example\Unit Tests\Acquisition - Apply Calibration.vi -x caraya-0.xml -r 0 -v 0 -i 0'
    }

    It 'expands a folder to the VIs directly inside it [REQ-052]' -Tag 'REQ-052' {
        $root = Join-Path $TestDrive 'workspace'
        $tests = Join-Path $root 'Tests'
        $nested = Join-Path $tests 'Nested'
        $source = Join-Path $root 'Source'
        New-Item -ItemType Directory -Path $nested -Force | Out-Null
        New-Item -ItemType Directory -Path $source -Force | Out-Null
        New-Item -ItemType File -Path (Join-Path $tests 'Pass.vi') | Out-Null
        New-Item -ItemType File -Path (Join-Path $tests 'Fail.vi') | Out-Null
        New-Item -ItemType File -Path (Join-Path $tests 'readme.txt') | Out-Null
        New-Item -ItemType File -Path (Join-Path $nested 'Skip.vi') | Out-Null
        New-Item -ItemType File -Path (Join-Path $source 'One.vi') | Out-Null

        $list = Get-CarayaTestPathList -TestPaths "Tests`r`nSource\One.vi"
        $vis = Expand-CarayaTestVis -Workspace $root -TestPaths $list
        $vis | Should -Be @('Tests/Fail.vi', 'Tests/Pass.vi', 'Source/One.vi')
    }

    It 'reports a JUnit document with a failure as failed [REQ-052]' -Tag 'REQ-052' {
        $failed = Join-Path $TestDrive 'failed.xml'
        $passed = Join-Path $TestDrive 'passed.xml'
        Set-Content -LiteralPath $failed -Value '<testsuites><testsuite name="Module"><testcase name="Fail"><failure message="nope"/></testcase></testsuite></testsuites>' -Encoding utf8
        Set-Content -LiteralPath $passed -Value '<testsuite name="Module" tests="1" failures="0"><testcase name="Pass"/></testsuite>' -Encoding utf8
        Test-CarayaJUnitFailed -ReportPath $failed | Should -Be $true
        Test-CarayaJUnitFailed -ReportPath $passed | Should -Be $false
    }
}
