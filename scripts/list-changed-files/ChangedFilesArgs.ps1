function Get-ChangedFileExtensionList {
    param(
        [string]$Extensions
    )

    if ([string]::IsNullOrWhiteSpace($Extensions)) {
        return @()
    }

    $items = @()
    foreach ($part in ($Extensions -split ',')) {
        $token = $part.Trim()
        if (-not $token) { continue }
        if (-not $token.StartsWith('.')) {
            $token = '.' + $token
        }
        $items += $token
    }
    # One array, including when there is a single extension. Callers assign this
    # directly. @() around the call stores that array as one entry.
    return ,$items
}

function Add-FlatExtensionToken {
    param(
        $Value,
        $Flat
    )

    if ($null -eq $Value) { return }
    # A wrapped list is one entry whose value is the extension array.
    # Walk it. [string] on that array is "System.Object[]", which drops .vi.
    if ($Value -isnot [string] -and $Value -is [System.Collections.IEnumerable]) {
        foreach ($child in $Value) {
            Add-FlatExtensionToken -Value $child -Flat $Flat
        }
        return
    }
    foreach ($part in ([string]$Value -split '[,\s]+')) {
        $token = $part.Trim()
        if (-not $token) { continue }
        if (-not $token.StartsWith('.')) { $token = '.' + $token }
        $Flat.Add($token)
    }
}

function Get-FlatExtensionList {
    param($Extensions)

    $flat = New-Object System.Collections.Generic.List[string]
    Add-FlatExtensionToken -Value $Extensions -Flat $flat
    return $flat.ToArray()
}

function Test-ChangedFileExtension {
    param(
        [Parameter(Mandatory)][string]$Path,
        $Extensions
    )

    $candidates = @(Get-FlatExtensionList -Extensions $Extensions)
    if ($candidates.Count -eq 0) {
        return $true
    }
    $extension = [System.IO.Path]::GetExtension($Path)
    foreach ($candidate in $candidates) {
        if ([string]::Equals($extension, $candidate, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }
    return $false
}

function Get-ChangedFilesFromNameStatus {
    param(
        [string[]]$NameStatusLines,
        $Extensions
    )

    $files = New-Object System.Collections.Generic.List[string]
    $added = New-Object System.Collections.Generic.List[string]
    $modified = New-Object System.Collections.Generic.List[object]
    $deleted = New-Object System.Collections.Generic.List[string]

    foreach ($line in @($NameStatusLines)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $parts = $line -split "`t"
        if ($parts.Count -lt 2) { continue }
        $code = $parts[0].Substring(0, 1).ToUpperInvariant()

        if ($code -eq 'R' -and $parts.Count -ge 3) {
            $basePath = $parts[1]
            $path = $parts[2]
            if (Test-ChangedFileExtension -Path $path -Extensions $Extensions) {
                $modified.Add([pscustomobject]@{ Path = $path; BasePath = $basePath })
                $files.Add($path)
            }
            continue
        }

        if ($code -eq 'C' -and $parts.Count -ge 3) {
            $path = $parts[2]
            if (Test-ChangedFileExtension -Path $path -Extensions $Extensions) {
                $added.Add($path)
                $files.Add($path)
            }
            continue
        }

        $path = $parts[1]
        if (-not (Test-ChangedFileExtension -Path $path -Extensions $Extensions)) { continue }
        switch ($code) {
            'M' {
                $modified.Add([pscustomobject]@{ Path = $path; BasePath = $path })
                $files.Add($path)
            }
            'A' {
                $added.Add($path)
                $files.Add($path)
            }
            'C' {
                $added.Add($path)
                $files.Add($path)
            }
            'D' {
                $deleted.Add($path)
            }
        }
    }

    # Plain arrays. @() around List[object] throws "Argument types do not match" on PowerShell 7.6.
    return [pscustomobject]@{
        Files    = $files.ToArray()
        Added    = $added.ToArray()
        Modified = $modified.ToArray()
        Deleted  = $deleted.ToArray()
    }
}

function Get-ChangedFilesSinceRef {
    param(
        [Parameter(Mandatory)][string]$BaseRef,
        [string]$Extensions
    )

    # Direct assignment. @() stores the returned extension array as one entry.
    $extensionList = Get-ChangedFileExtensionList -Extensions $Extensions
    $nameStatus = Get-GitNameStatusSinceRef -BaseRef $BaseRef
    return Get-ChangedFilesFromNameStatus -NameStatusLines $nameStatus -Extensions $extensionList
}

function Get-GitNameStatusSinceRef {
    param(
        [Parameter(Mandatory)][string]$BaseRef
    )

    $nameStatus = & git -c core.quotepath=false diff --name-status "${BaseRef}...HEAD"
    if ($LASTEXITCODE -ne 0) {
        throw "git diff --name-status ${BaseRef}...HEAD failed with exit code $LASTEXITCODE"
    }
    return @($nameStatus)
}

function ConvertTo-ComparableRelativePath {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    $trimmed = ($Path -replace '\\', '/').Trim()
    while ($trimmed.StartsWith('./')) { $trimmed = $trimmed.Substring(2) }
    return $trimmed.Trim([char]'/')
}

function ConvertTo-WorkspaceRelativePath {
    param(
        [Parameter(Mandatory)][string]$Workspace,
        [Parameter(Mandatory)][string]$FullPath
    )

    $pathTrimChars = [char[]]@('\', '/')
    $root = [System.IO.Path]::GetFullPath($Workspace).TrimEnd($pathTrimChars)
    $full = [System.IO.Path]::GetFullPath($FullPath).TrimEnd($pathTrimChars)
    $comparison = [System.StringComparison]::OrdinalIgnoreCase
    if ([string]::Equals($root, $full, $comparison)) { return '' }
    $separator = [System.IO.Path]::DirectorySeparatorChar
    if (-not $full.StartsWith($root + $separator, $comparison)) { return $null }
    return ConvertTo-ComparableRelativePath -Path $full.Substring($root.Length + 1)
}

function Get-LvlibChangedPaths {
    param(
        [Parameter(Mandatory)]$Groups
    )

    $paths = New-Object System.Collections.Generic.List[string]
    foreach ($path in @($Groups.Files)) {
        if ($path) { $paths.Add($path) }
    }
    foreach ($path in @($Groups.Deleted)) {
        if ($path) { $paths.Add($path) }
    }
    foreach ($item in @($Groups.Modified)) {
        if ($null -eq $item) { continue }
        if ($item.BasePath) { $paths.Add([string]$item.BasePath) }
    }
    return $paths
}

function Resolve-LvlibUrl {
    param(
        [Parameter(Mandatory)][string]$LvlibFullPath,
        [Parameter(Mandatory)][string]$Url
    )

    $decoded = [Uri]::UnescapeDataString($Url.Trim())
    if ([string]::IsNullOrWhiteSpace($decoded)) { return $null }
    if ([System.IO.Path]::IsPathRooted($decoded)) {
        return [System.IO.Path]::GetFullPath($decoded)
    }
    # LabVIEW stores a relative URL from the library file itself, so "../<name>" sits beside it.
    $relative = $decoded -replace '[\\/]', [string][System.IO.Path]::DirectorySeparatorChar
    return [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($LvlibFullPath, $relative))
}

function Get-LvlibMemberPaths {
    param(
        [Parameter(Mandatory)][string]$Workspace,
        [Parameter(Mandatory)][string]$LvlibFullPath
    )

    $members = New-Object System.Collections.Generic.List[string]
    [xml]$document = Get-Content -LiteralPath $LvlibFullPath -Raw
    $lvlibFull = [System.IO.Path]::GetFullPath($LvlibFullPath)
    # Friends List entries grant access; they are not members.
    foreach ($node in @($document.SelectNodes('//Item[@URL and not(starts-with(@Type, "Friend"))]'))) {
        if ($null -eq $node) { continue }
        $url = [string]$node.GetAttribute('URL')
        if ([string]::IsNullOrWhiteSpace($url)) { continue }
        $full = Resolve-LvlibUrl -LvlibFullPath $lvlibFull -Url $url
        if ([string]::IsNullOrWhiteSpace($full)) { continue }
        if ([string]::Equals($full, $lvlibFull, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        $relative = ConvertTo-WorkspaceRelativePath -Workspace $Workspace -FullPath $full
        if ($relative) { $members.Add($relative) }
    }
    return $members
}

function Get-AffectedLvlibs {
    param(
        [Parameter(Mandatory)][string]$Workspace,
        [string[]]$ChangedPaths,
        [switch]$IncludeParentLvlibs
    )

    $changed = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($path in @($ChangedPaths)) {
        $key = ConvertTo-ComparableRelativePath -Path $path
        if ($key) { [void]$changed.Add($key) }
    }

    $libraries = @(Get-ChildItem -LiteralPath $Workspace -Filter '*.lvlib' -Recurse -File | Where-Object {
        $_.Extension.Equals('.lvlib', [System.StringComparison]::OrdinalIgnoreCase)
    } | Where-Object {
        $relative = ConvertTo-WorkspaceRelativePath -Workspace $Workspace -FullPath $_.FullName
        $segments = @($relative -split '/')
        $segments -notcontains '.git'
    })

    $direct = New-Object System.Collections.Generic.List[string]
    $parentsByChild = @{}
    foreach ($library in $libraries) {
        $relative = ConvertTo-WorkspaceRelativePath -Workspace $Workspace -FullPath $library.FullName
        if (-not $relative) { continue }
        $selected = $changed.Contains($relative)
        foreach ($member in @(Get-LvlibMemberPaths -Workspace $Workspace -LvlibFullPath $library.FullName)) {
            if ($changed.Contains($member)) { $selected = $true }
            if ([System.IO.Path]::GetExtension($member).Equals('.lvlib', [System.StringComparison]::OrdinalIgnoreCase)) {
                if (-not $parentsByChild.ContainsKey($member)) {
                    $parentsByChild[$member] = New-Object System.Collections.Generic.List[string]
                }
                $parentsByChild[$member].Add($relative)
            }
        }
        if ($selected) { $direct.Add($relative) }
    }

    $affected = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($path in $direct) { [void]$affected.Add($path) }
    if ($IncludeParentLvlibs) {
        $pending = New-Object System.Collections.Generic.Queue[string]
        foreach ($path in $direct) { $pending.Enqueue($path) }
        while ($pending.Count -gt 0) {
            $child = $pending.Dequeue()
            if (-not $parentsByChild.ContainsKey($child)) { continue }
            foreach ($parent in @($parentsByChild[$child])) {
                if ($affected.Add($parent)) { $pending.Enqueue($parent) }
            }
        }
    }

    return @($affected | Sort-Object)
}
