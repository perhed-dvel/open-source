#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'ZipFolder.Workflow' {
    $meta = @{
        requirement = 'REQ-051'
        Owner       = 'NI'
        Evidence    = 'tests/pester/ZipFolder.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'zip-folder' 'ZipFolderArgs.ps1')
    }

    It 'validates action.yml exists [REQ-051]' -Tag 'REQ-051' {
        Test-Path (Join-Path $repoRoot 'zip-folder' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-051]' -Tag 'REQ-051' {
        Test-Path (Join-Path $repoRoot 'scripts' 'zip-folder' 'ZipFolder.ps1') | Should -Be $true
        Test-Path (Join-Path $repoRoot 'scripts' 'zip-folder' 'ZipFolderArgs.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-051]' -Tag 'REQ-051' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'zip-folder' `
            -ArgsJson '{"SourceDirectory":"Source/ModuleA","DestinationPath":"artifacts/ModuleA.zip"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with an absolute destination [REQ-051]' -Tag 'REQ-051' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'zip-folder' `
            -ArgsJson '{"SourceDirectory":"Source/ModuleA","DestinationPath":"D:\\drops\\ModuleA.zip"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'writes a nested file into a relative zip and an absolute zip [REQ-051]' -Tag 'REQ-051' {
        $workspace = Join-Path $TestDrive 'workspace'
        $nested = Join-Path $workspace 'Source\ModuleA\Nested'
        New-Item -ItemType Directory -Path $nested -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $nested 'note.txt') -Value 'hello' -Encoding ascii -NoNewline
        New-Item -ItemType Directory -Path (Join-Path $workspace 'Source\ModuleA\Empty') -Force | Out-Null

        Push-Location $workspace
        try {
            $relativeZip = Compress-WorkspaceFolder -SourceDirectory 'Source/ModuleA' -DestinationPath 'artifacts/ModuleA'
            $absoluteZip = Compress-WorkspaceFolder -SourceDirectory 'Source/ModuleA' -DestinationPath (Join-Path $TestDrive 'drops/ModuleA.zip')
        }
        finally {
            Pop-Location
        }

        $relativeZip | Should -Be ([System.IO.Path]::GetFullPath((Join-Path $workspace 'artifacts/ModuleA.zip')))
        $absoluteZip | Should -Be ([System.IO.Path]::GetFullPath((Join-Path $TestDrive 'drops/ModuleA.zip')))
        foreach ($zipPath in @($relativeZip, $absoluteZip)) {
            $archive = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
            try {
                $names = @($archive.Entries | ForEach-Object { $_.FullName -replace '\\', '/' })
                $names | Should -Contain 'Nested/note.txt'
                $entry = $archive.GetEntry('Nested/note.txt')
                if (-not $entry) { $entry = $archive.GetEntry('Nested\note.txt') }
                $reader = New-Object System.IO.StreamReader($entry.Open())
                try { $reader.ReadToEnd() | Should -Be 'hello' }
                finally { $reader.Dispose() }
            }
            finally {
                $archive.Dispose()
            }
        }
    }
}
