#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'ListFiles.Workflow' {
    $meta = @{
        requirement = 'REQ-054'
        Owner       = 'NI'
        Evidence    = 'tests/pester/ListFiles.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'list-files' 'ListedFilesArgs.ps1')
    }

    It 'validates action.yml exists [REQ-054]' -Tag 'REQ-054' {
        Test-Path (Join-Path $repoRoot 'list-files' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-054]' -Tag 'REQ-054' {
        Test-Path (Join-Path $repoRoot 'scripts' 'list-files' 'ListFiles.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-054]' -Tag 'REQ-054' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'list-files' `
            -ArgsJson '{"Directory":"src"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with all parameters [REQ-054]' -Tag 'REQ-054' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'list-files' `
            -ArgsJson '{"Directory":"src","Extensions":".vi,.ctl"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'lists files under a directory and filters by extension [REQ-054]' -Tag 'REQ-054' {
        $root = Join-Path $TestDrive 'workspace'
        $keep = Join-Path $root 'keep'
        $nested = Join-Path $keep 'nested'
        $git = Join-Path $keep '.git'
        $other = Join-Path $root 'other'
        New-Item -ItemType Directory -Path $nested, $git, $other -Force | Out-Null
        New-Item -ItemType File -Path (Join-Path $keep 'A.vi'), (Join-Path $nested 'B.ctl'), (Join-Path $keep 'Skip.md'), (Join-Path $git 'Secret.vi'), (Join-Path $other 'C.vi') -Force | Out-Null

        $vi = @(Get-ListedFiles -Workspace $root -Directory 'keep' -Extensions '.vi')
        $vi | Should -Be @('keep/A.vi')
        $plain = @(Get-ListedFiles -Workspace $root -Directory 'keep' -Extensions 'vi,ctl')
        $plain | Should -Be @('keep/A.vi', 'keep/nested/B.ctl')
        $all = @(Get-ListedFiles -Workspace $root -Directory 'keep')
        $all | Should -Be @('keep/A.vi', 'keep/nested/B.ctl', 'keep/Skip.md')
        { Get-ListedFiles -Workspace $root -Directory 'missing' } | Should -Throw
        { Get-ListedFiles -Workspace $keep -Directory '..' } | Should -Throw
    }
}
