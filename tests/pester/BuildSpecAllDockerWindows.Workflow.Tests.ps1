#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'BuildSpecAllDockerWindows.Workflow' {
    $meta = @{
        requirement = 'REQ-049'
        Owner       = 'NI'
        Evidence    = 'tests/pester/BuildSpecAllDockerWindows.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'build-spec-all-docker-windows' 'BuildSpecAllArgs.ps1')
    }

    It 'validates action.yml exists [REQ-049]' -Tag 'REQ-049' {
        Test-Path (Join-Path $repoRoot 'build-spec-all-docker-windows' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-049]' -Tag 'REQ-049' {
        Test-Path (Join-Path $repoRoot 'scripts' 'build-spec-all-docker-windows' 'BuildSpecAllDockerWindows.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-049]' -Tag 'REQ-049' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'build-spec-all-docker-windows' `
            -ArgsJson '{"ProjectPaths":"Source\\ModuleA\\ModuleA.lvproj","MinimumSupportedLVVersion":"2026","SupportedBitness":"64"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with all parameters [REQ-049]' -Tag 'REQ-049' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'build-spec-all-docker-windows' `
            -ArgsJson '{"ProjectPaths":"Source\\ModuleA\\ModuleA.lvproj\nSource\\ModuleB\\ModuleB.lvproj","MinimumSupportedLVVersion":"2026","SupportedBitness":"64","TargetName":"My Computer","Major":1,"Minor":2,"Patch":0,"Build":15,"Commit":"abc1234","DockerImage":"nationalinstruments/labview","ImageTag":"2026q3-windows","SkipPullIfPresent":true}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'keeps each line as one Windows project path [REQ-049]' -Tag 'REQ-049' {
        $projects = Get-BuildSpecProjectList -ProjectPaths "Source\ModuleA\ModuleA.lvproj`r`n`r`nSource\ModuleB\ModuleB.lvproj"
        $projects[0] | Should -Be 'Source\ModuleA\ModuleA.lvproj'
        $projects[1] | Should -Be 'Source\ModuleB\ModuleB.lvproj'
    }

    It 'passes the same version to every project and does not name a build spec [REQ-049]' -Tag 'REQ-049' {
        $common = @{
            ScriptPath                 = 'BuildSpecDockerWindows.ps1'
            MinimumSupportedLVVersion  = '2026'
            SupportedBitness           = '64'
            Major                      = 1
            Minor                      = 2
            Patch                      = 0
            Build                      = 15
            Commit                     = 'abc1234'
        }
        $first = Get-BuildSpecAllArgumentList @common -ProjectPath 'Source\ModuleA\ModuleA.lvproj'
        $second = Get-BuildSpecAllArgumentList @common -ProjectPath 'Source\ModuleB\ModuleB.lvproj' -SkipPullIfPresent
        ($first -join ' ') | Should -Be '-NoProfile -File BuildSpecDockerWindows.ps1 -MinimumSupportedLVVersion 2026 -SupportedBitness 64 -ProjectPath Source\ModuleA\ModuleA.lvproj -DockerImage nationalinstruments/labview -ImageTag 2026q1-windows -Major 1 -Minor 2 -Patch 0 -Build 15 -Commit abc1234'
        ($second -join ' ') | Should -Be '-NoProfile -File BuildSpecDockerWindows.ps1 -MinimumSupportedLVVersion 2026 -SupportedBitness 64 -ProjectPath Source\ModuleB\ModuleB.lvproj -DockerImage nationalinstruments/labview -ImageTag 2026q1-windows -Major 1 -Minor 2 -Patch 0 -Build 15 -Commit abc1234 -SkipPullIfPresent'
        ($first -join ' ') | Should -Not -Match 'BuildSpecName'
    }
}
