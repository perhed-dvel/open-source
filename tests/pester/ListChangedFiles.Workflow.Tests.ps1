#requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Describe 'ListChangedFiles.Workflow' {
    $meta = @{
        requirement = 'REQ-053'
        Owner       = 'NI'
        Evidence    = 'tests/pester/ListChangedFiles.Workflow.Tests.ps1'
    }

    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module (Join-Path $repoRoot 'actions' 'OpenSourceActions.psd1') -Force
        . (Join-Path $repoRoot 'scripts' 'list-changed-files' 'ChangedFilesArgs.ps1')
    }

    It 'validates action.yml exists [REQ-053]' -Tag 'REQ-053' {
        Test-Path (Join-Path $repoRoot 'list-changed-files' 'action.yml') | Should -Be $true
    }

    It 'validates implementation script exists [REQ-053]' -Tag 'REQ-053' {
        Test-Path (Join-Path $repoRoot 'scripts' 'list-changed-files' 'ListChangedFiles.ps1') | Should -Be $true
    }

    It 'executes dry-run with only required parameters [REQ-053]' -Tag 'REQ-053' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'list-changed-files' `
            -ArgsJson '{"BaseRef":"origin/develop"}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'executes dry-run with all parameters [REQ-053]' -Tag 'REQ-053' {
        & "$repoRoot/actions/Invoke-OSAction.ps1" `
            -ActionName 'list-changed-files' `
            -ArgsJson '{"BaseRef":"origin/main","Extensions":".vi,.ctl","IncludeParentLvlibs":true}' `
            -DryRun
        $LASTEXITCODE | Should -Be 0
    }

    It 'keeps a rename base path and omits deleted files from the head list [REQ-053]' -Tag 'REQ-053' {
        $lines = @(
            "M`tsrc/Foo.vi",
            "A`tsrc/New.ctl",
            "D`tsrc/Old.vit",
            "R100`tsrc/OldName.vi`tsrc/NewName.vi",
            "M`tREADME.md",
            "C100`tsrc/CopiedFrom.vi`tsrc/Copied.vi"
        )
        $groups = Get-ChangedFilesFromNameStatus -NameStatusLines $lines
        @($groups.Files) | Should -Be @('src/Foo.vi', 'src/New.ctl', 'src/NewName.vi', 'README.md', 'src/Copied.vi')
        @($groups.Added) | Should -Be @('src/New.ctl', 'src/Copied.vi')
        @($groups.Deleted) | Should -Be @('src/Old.vit')
        @($groups.Modified).Count | Should -Be 2
        $groups.Modified[0].Path | Should -Be 'src/Foo.vi'
        $groups.Modified[0].BasePath | Should -Be 'src/Foo.vi'
        $groups.Modified[1].Path | Should -Be 'src/NewName.vi'
        $groups.Modified[1].BasePath | Should -Be 'src/OldName.vi'
    }

    It 'filters by extension with or without a leading dot [REQ-053]' -Tag 'REQ-053' {
        $lines = @(
            "M`tsrc/Foo.vi",
            "A`tsrc/New.ctl",
            "D`tsrc/Old.vit",
            "R100`tsrc/OldName.vi`tsrc/NewName.vi",
            "M`tREADME.md"
        )
        $dotted = Get-ChangedFilesFromNameStatus -NameStatusLines $lines -Extensions @('.vi')
        $plain = Get-ChangedFilesFromNameStatus -NameStatusLines $lines -Extensions (Get-ChangedFileExtensionList -Extensions 'vi')
        @($dotted.Files) | Should -Be @('src/Foo.vi', 'src/NewName.vi')
        @($plain.Files) | Should -Be @('src/Foo.vi', 'src/NewName.vi')
        @($dotted.Deleted).Count | Should -Be 0
        @($dotted.Added).Count | Should -Be 0
    }

    It 'selects a library whose member changed and skips its parent [REQ-053]' -Tag 'REQ-053' {
        $root = Join-Path $TestDrive 'workspace'
        $parent = Join-Path $root 'Parent'
        $child = Join-Path $root 'Child'
        $grand = Join-Path $root 'Grand'
        New-Item -ItemType Directory -Path $parent, $child, $grand -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $grand 'Grand.lvlib') -Encoding utf8 -Value @'
<?xml version="1.0" encoding="utf-8"?>
<Library LVVersion="20080000">
  <Item Name="Parent.lvlib" Type="LVLib" URL="../../Parent/Parent.lvlib"/>
</Library>
'@
        Set-Content -LiteralPath (Join-Path $parent 'Parent.lvlib') -Encoding utf8 -Value @'
<?xml version="1.0" encoding="utf-8"?>
<Library LVVersion="20080000">
  <Item Name="Parent.lvlib" Type="LVLib" URL="../Parent.lvlib"/>
  <Item Name="Foo.vi" Type="VI" URL="../Foo.vi"/>
  <Item Name="Child.lvlib" Type="LVLib" URL="../../Child/Child.lvlib"/>
</Library>
'@
        Set-Content -LiteralPath (Join-Path $child 'Child.lvlib') -Encoding utf8 -Value @'
<?xml version="1.0" encoding="utf-8"?>
<Library LVVersion="20080000">
  <Item Name="Child.lvlib" Type="LVLib" URL="../Child.lvlib"/>
  <Item Name="Bar.vi" Type="VI" URL="../Bar.vi"/>
</Library>
'@

        $member = Get-AffectedLvlibs -Workspace $root -ChangedPaths @('Child/Bar.vi')
        @($member) | Should -Be @('Child/Child.lvlib')
        $withParents = Get-AffectedLvlibs -Workspace $root -ChangedPaths @('Child/Bar.vi') -IncludeParentLvlibs
        @($withParents) | Should -Be @('Child/Child.lvlib', 'Grand/Grand.lvlib', 'Parent/Parent.lvlib')
        $self = Get-AffectedLvlibs -Workspace $root -ChangedPaths @('Parent/Parent.lvlib')
        @($self) | Should -Be @('Grand/Grand.lvlib', 'Parent/Parent.lvlib')
        $deleted = Get-AffectedLvlibs -Workspace $root -ChangedPaths @('Child/Bar.vi')
        @($deleted) | Should -Be @('Child/Child.lvlib')
        $unrelated = Get-AffectedLvlibs -Workspace $root -ChangedPaths @('README.md')
        @($unrelated).Count | Should -Be 0
    }

    It 'resolves a member URL relative to the lvlib file [REQ-053]' -Tag 'REQ-053' {
        $root = Join-Path $TestDrive 'dqmh'
        $logger = Join-Path $root 'DQMH_Example/Libraries/Logger'
        New-Item -ItemType Directory -Path $logger -Force | Out-Null
        $lvlib = Join-Path $logger 'Logger.lvlib'
        $expected = [System.IO.Path]::GetFullPath((Join-Path $logger 'Main.vi'))
        foreach ($url in @('../Main.vi', 'Main.vi', '../Logger/Main.vi')) {
            Resolve-LvlibUrl -LvlibFullPath $lvlib -Url $url | Should -Be $expected
        }
        Set-Content -LiteralPath $lvlib -Encoding utf8 -Value @'
<?xml version="1.0" encoding="utf-8"?>
<Library LVVersion="20080000">
  <Item Name="Logger.lvlib" Type="LVLib" URL="../Logger.lvlib"/>
  <Item Name="Main.vi" Type="VI" URL="../Main.vi"/>
</Library>
'@
        $affected = Get-AffectedLvlibs -Workspace $root -ChangedPaths @('DQMH_Example/Libraries/Logger/Main.vi')
        @($affected) | Should -Be @('DQMH_Example/Libraries/Logger/Logger.lvlib')
        $unfiltered = Get-ChangedFilesFromNameStatus -NameStatusLines @("M`tDQMH_Example/Libraries/Logger/Main.vi")
        $changedPaths = @(Get-LvlibChangedPaths -Groups $unfiltered)
        @(Get-AffectedLvlibs -Workspace $root -ChangedPaths $changedPaths) |
            Should -Be @('DQMH_Example/Libraries/Logger/Logger.lvlib')
        New-Item -ItemType File -Path (Join-Path $logger 'Main.vi') -Force | Out-Null
        New-Item -ItemType File -Path (Join-Path $root 'DQMH_Example/Libraries/Main.vi') -Force | Out-Null
        Resolve-LvlibUrl -LvlibFullPath $lvlib -Url '../Main.vi' | Should -Be $expected
        $ownsNeighbor = Test-LvlibOwnsNeighborPath `
            -LibraryRelative 'DQMH_Example/Libraries/Logger/Logger.lvlib' `
            -MemberRelative 'DQMH_Example/Libraries/Main.vi' `
            -ChangedPaths @('DQMH_Example/Libraries/Logger/Main.vi')
        $ownsNeighbor | Should -BeTrue
    }
}
