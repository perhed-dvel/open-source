function Get-CarayaTestPathList {
    param(
        [Parameter(Mandatory)][string]$TestPaths
    )

    # Each line is one path, the same Windows path string the action receives.
    $items = @(
        $TestPaths -split '\r?\n' |
            ForEach-Object { $_.Trim() } |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    )
    if ($items.Count -eq 0) {
        throw 'At least one test path is required.'
    }
    return ,$items
}

function Test-CarayaPathInsideWorkspace {
    param(
        [Parameter(Mandatory)][string]$Workspace,
        [Parameter(Mandatory)][string]$Child
    )

    $parentFull = [System.IO.Path]::GetFullPath($Workspace).TrimEnd('\', '/')
    $childFull = [System.IO.Path]::GetFullPath($Child).TrimEnd('\', '/')
    $comparison = [System.StringComparison]::OrdinalIgnoreCase
    if ([string]::Equals($parentFull, $childFull, $comparison)) {
        return $true
    }
    $separator = [System.IO.Path]::DirectorySeparatorChar
    return $childFull.StartsWith($parentFull + $separator, $comparison)
}

function Expand-CarayaTestVis {
    param(
        [Parameter(Mandatory)][string]$Workspace,
        [Parameter(Mandatory)][string[]]$TestPaths
    )

    $vis = @()
    foreach ($relative in $TestPaths) {
        if ([System.IO.Path]::IsPathRooted($relative)) {
            throw "Path must be relative to the workspace: $relative"
        }
        $portable = ($relative -replace '\\', '/').Trim('/')
        if (-not $portable) {
            throw "Path must be relative to the workspace: $relative"
        }
        $platformRelative = $portable -replace '/', [System.IO.Path]::DirectorySeparatorChar
        $full = [System.IO.Path]::GetFullPath((Join-Path $Workspace $platformRelative))
        if (-not (Test-CarayaPathInsideWorkspace -Workspace $Workspace -Child $full)) {
            throw "Test path resolves outside the workspace: $relative"
        }
        if (-not (Test-Path -LiteralPath $full)) {
            throw "Test path not found: $relative"
        }
        if (Test-Path -LiteralPath $full -PathType Leaf) {
            $extension = [System.IO.Path]::GetExtension($full)
            if (-not $extension.Equals('.vi', [System.StringComparison]::OrdinalIgnoreCase)) {
                throw "Test path is not a VI or a folder: $relative"
            }
            $vis += $portable
            continue
        }
        if (-not (Test-Path -LiteralPath $full -PathType Container)) {
            throw "Test path is not a VI or a folder: $relative"
        }
        $files = @(Get-ChildItem -LiteralPath $full -Filter '*.vi' -File | Sort-Object Name)
        if ($files.Count -eq 0) {
            throw "No VIs found directly in ${relative}."
        }
        foreach ($file in $files) {
            $vis += ($portable + '/' + $file.Name)
        }
    }
    return ,$vis
}

function Get-CarayaCliViPath {
    param(
        [Parameter(Mandatory)][string]$LabVIEWPath
    )

    $root = (Split-Path -Parent $LabVIEWPath).TrimEnd('\')
    return ($root + '\vi.lib\addons\_JKI Toolkits\Caraya\Caraya CLI.vi')
}

function Get-CarayaCliArguments {
    param(
        [Parameter(Mandatory)][string]$LabVIEWPath,
        [Parameter(Mandatory)][string]$TestViPath,
        [Parameter(Mandatory)][string]$ReportPath
    )

    $cli = @(
        (Get-CarayaCliViPath -LabVIEWPath $LabVIEWPath),
        '--',
        '-s', $TestViPath,
        '-x', $ReportPath,
        '-r', '0',
        '-v', '0',
        '-i', '0'
    )
    return ,$cli
}

function Merge-CarayaJUnitReports {
    param(
        [Parameter(Mandatory)][string[]]$ReportPaths,
        [Parameter(Mandatory)][string]$DestinationPath
    )

    $merged = New-Object System.Xml.XmlDocument
    $declaration = $merged.CreateXmlDeclaration('1.0', 'utf-8', $null)
    $merged.AppendChild($declaration) | Out-Null
    $root = $merged.CreateElement('testsuites')
    $merged.AppendChild($root) | Out-Null
    foreach ($reportPath in $ReportPaths) {
        $doc = New-Object System.Xml.XmlDocument
        $doc.Load($reportPath)
        $documentElement = $doc.DocumentElement
        $nodes = @()
        if ($null -ne $documentElement -and $documentElement.Name -eq 'testsuites') {
            $nodes = @($documentElement.SelectNodes('testsuite'))
        }
        elseif ($null -ne $documentElement -and $documentElement.Name -eq 'testsuite') {
            $nodes = @($documentElement)
        }
        else {
            $nodes = @($doc.SelectNodes('//testsuite'))
        }
        foreach ($node in $nodes) {
            if ($null -eq $node) { continue }
            $imported = $merged.ImportNode($node, $true)
            $root.AppendChild($imported) | Out-Null
        }
    }
    $parent = Split-Path -Parent $DestinationPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $merged.Save($DestinationPath)
}

function Test-CarayaJUnitFailed {
    param(
        [Parameter(Mandatory)][string]$ReportPath
    )

    [xml]$doc = Get-Content -LiteralPath $ReportPath -Raw
    $failures = @($doc.SelectNodes('//failure'))
    $errors = @($doc.SelectNodes('//error'))
    if ($failures.Count -gt 0 -or $errors.Count -gt 0) {
        return $true
    }
    foreach ($suite in @($doc.SelectNodes('//testsuite'))) {
        if ($null -eq $suite) { continue }
        $failureCount = $suite.GetAttribute('failures')
        $errorCount = $suite.GetAttribute('errors')
        if (-not [string]::IsNullOrWhiteSpace($failureCount) -and [int]$failureCount -gt 0) {
            return $true
        }
        if (-not [string]::IsNullOrWhiteSpace($errorCount) -and [int]$errorCount -gt 0) {
            return $true
        }
    }
    return $false
}
