#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'BuildSpecMultiDockerWindows.Workflow' {
    $meta = @{
        requirement = 'REQ-050'
        Owner       = 'NI'
        Evidence    = 'tests/pester/BuildSpecMultiDockerWindows.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'build-spec-docker-windows' 'BuildSpecArgs.ps1')
    }

    It 'validates action.yml exists [REQ-050]' -Tag 'REQ-050' {
        Test-Path (Join-Path $repoRoot 'build-spec-multi-docker-windows' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-050]' -Tag 'REQ-050' {
        Test-Path (Join-Path $repoRoot 'scripts' 'build-spec-multi-docker-windows' 'BuildSpecMultiDockerWindows.ps1') | Should -Be $true
        Test-Path (Join-Path $repoRoot 'scripts' 'build-spec-multi-docker-windows' 'build-spec-multi.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-050]' -Tag 'REQ-050' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'build-spec-multi-docker-windows' `
            -ArgsJson '{"ProjectPaths":"Source\\ModuleA\\ModuleA.lvproj","MinimumSupportedLVVersion":"2026","SupportedBitness":"64"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with all parameters [REQ-050]' -Tag 'REQ-050' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'build-spec-multi-docker-windows' `
            -ArgsJson '{"ProjectPaths":"Source\\ModuleA\\ModuleA.lvproj\nSource\\ModuleB\\ModuleB.lvproj","MinimumSupportedLVVersion":"2026","SupportedBitness":"64","TargetName":"My Computer","Major":1,"Minor":2,"Patch":0,"Build":15,"Commit":"abc1234","DockerImage":"nationalinstruments/labview","ImageTag":"2026q3-windows","SkipPullIfPresent":true}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'uses port 3363 for version stamping and the build, and omits the build spec name when empty [REQ-050]' -Tag 'REQ-050' {
        $buildSpec = Get-Content -Raw (Join-Path $repoRoot 'scripts\build-spec-docker-windows\build-spec.ps1')
        $buildSpec | Should -Match 'Get-SetBuildVersionArguments'
        $buildSpec | Should -Match 'LabVIEWCLI @versionArgs'
        $buildSpec | Should -Match 'Get-ExecuteBuildSpecArguments'
        $buildSpec | Should -Match 'LabVIEWCLI @cliArgs'
        $versionArgs = Get-SetBuildVersionArguments `
            -LabVIEWPath 'C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe' `
            -VIPath 'C:\actions\scripts\build-spec-helpers\SetBuildVersionCaller.vi' `
            -ProjectPath 'C:\workspace\Source\ModuleA\ModuleA.lvproj' `
            -Version '1.2.0.15'
        $buildArgs = Get-ExecuteBuildSpecArguments `
            -LabVIEWPath 'C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe' `
            -ProjectPath 'C:\workspace\Source\ModuleA\ModuleA.lvproj'
        ($versionArgs -join ' ') | Should -Be '-OperationName RunVI -LabVIEWPath C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe -VIPath C:\actions\scripts\build-spec-helpers\SetBuildVersionCaller.vi C:\workspace\Source\ModuleA\ModuleA.lvproj "" "" 1.2.0.15 -PortNumber 3363 -Headless'
        ($buildArgs -join ' ') | Should -Be '-OperationName ExecuteBuildSpec -LabVIEWPath C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe -ProjectPath C:\workspace\Source\ModuleA\ModuleA.lvproj -PortNumber 3363 -Headless'
        ($buildArgs -join ' ') | Should -Not -Match 'BuildSpecName'
    }
}
