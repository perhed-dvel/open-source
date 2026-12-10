#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'MassCompile.Workflow' {
    $meta = @{
        requirement = 'REQ-046'
        Owner       = 'NI'
        Evidence    = 'tests/pester/MassCompile.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'mass-compile' 'MassCompileArgs.ps1')
        . (Join-Path $repoRoot 'scripts' 'labview-cli-docker' 'WindowsContainer.ps1')
    }

    It 'validates action.yml exists [REQ-046]' -Tag 'REQ-046' {
        Test-Path (Join-Path $repoRoot 'mass-compile' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-046]' -Tag 'REQ-046' {
        Test-Path (Join-Path $repoRoot 'scripts' 'mass-compile' 'MassCompile.ps1') | Should -Be $true
    }

    It 'validates inner script exists [REQ-046]' -Tag 'REQ-046' {
        Test-Path (Join-Path $repoRoot 'scripts' 'mass-compile' 'mass-compile-inner.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-046]' -Tag 'REQ-046' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'mass-compile' `
            -ArgsJson '{"MinimumSupportedLVVersion":"2026","SupportedBitness":"64","DirectoryToCompile":"Source"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with all parameters [REQ-046]' -Tag 'REQ-046' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'mass-compile' `
            -ArgsJson '{"MinimumSupportedLVVersion":"2026","SupportedBitness":"64","DirectoryToCompile":"Source","MassCompileLogFile":"mass-compile.log","NumOfVIsToCache":20,"DockerImage":"nationalinstruments/labview","ImageTag":"2026q3-windows","SkipPullIfPresent":true}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'builds MassCompile LabVIEWCLI arguments [REQ-046]' -Tag 'REQ-046' {
        $cli = Get-MassCompileLabVIEWCliArguments `
            -LabVIEWPath 'C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe' `
            -DirectoryToCompile 'C:\workspace\Source' `
            -MassCompileLogFile 'C:\workspace\mass-compile.log' `
            -NumOfVIsToCache 20
        $cli -join ' ' | Should -Be '-OperationName MassCompile -DirectoryToCompile C:\workspace\Source -LabVIEWPath C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe -MassCompileLogFile C:\workspace\mass-compile.log -NumOfVIsToCache 20 -Headless'
    }

    It 'maps a workspace-relative directory into the container [REQ-046]' -Tag 'REQ-046' {
        ConvertTo-ContainerWorkspacePath -RelativePath 'Source/Nested' | Should -Be 'C:\workspace\Source\Nested'
        Get-ContainerLabVIEWExecutable -Version '2026' -Bitness '64' | Should -Be 'C:\Program Files\National Instruments\LabVIEW 2026\LabVIEW.exe'
    }
}
