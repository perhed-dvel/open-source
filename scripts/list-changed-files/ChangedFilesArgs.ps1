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
    return ,$items
}

function Test-ChangedFileExtension {
    param(
        [Parameter(Mandatory)][string]$Path,
        [string[]]$Extensions
    )

    # An unbound [string[]] is $null, and @($null) has one element.
    $candidates = @($Extensions | Where-Object { $_ })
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
        [string[]]$Extensions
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

    $extensionList = @(Get-ChangedFileExtensionList -Extensions $Extensions)
    $nameStatus = & git -c core.quotepath=false diff --name-status "${BaseRef}...HEAD"
    if ($LASTEXITCODE -ne 0) {
        throw "git diff --name-status ${BaseRef}...HEAD failed with exit code $LASTEXITCODE"
    }
    return Get-ChangedFilesFromNameStatus -NameStatusLines @($nameStatus) -Extensions $extensionList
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

function Get-RelativeParentPath {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    $slash = $Path.LastIndexOf('/')
    if ($slash -lt 0) { return '' }
    return $Path.Substring(0, $slash)
}

function Get-RelativeLeafName {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    $slash = $Path.LastIndexOf('/')
    if ($slash -lt 0) { return $Path }
    return $Path.Substring($slash + 1)
}

function Test-LvlibOwnsNeighborPath {
    param(
        [Parameter(Mandatory)][string]$LibraryRelative,
        [Parameter(Mandatory)][string]$MemberRelative,
        [Parameter(Mandatory)]$ChangedPaths
    )

    $comparison = [System.StringComparison]::OrdinalIgnoreCase
    $libraryDir = Get-RelativeParentPath -Path (ConvertTo-ComparableRelativePath -Path $LibraryRelative)
    $memberPath = ConvertTo-ComparableRelativePath -Path $MemberRelative
    $memberDir = Get-RelativeParentPath -Path $memberPath
    $parentDir = Get-RelativeParentPath -Path $libraryDir
    $besideLibrary = [string]::Equals($memberDir, $libraryDir, $comparison) -or
        [string]::Equals($memberDir, $parentDir, $comparison)
    if (-not $besideLibrary) { return $false }

    $leaf = Get-RelativeLeafName -Path $memberPath
    if (-not $leaf) { return $false }
    foreach ($path in @($ChangedPaths)) {
        $key = ConvertTo-ComparableRelativePath -Path $path
        if (-not $key) { continue }
        if (-not [string]::Equals((Get-RelativeParentPath -Path $key), $libraryDir, $comparison)) { continue }
        if ([string]::Equals((Get-RelativeLeafName -Path $key), $leaf, $comparison)) { return $true }
    }
    return $false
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
    # "../Main.vi" drops the .lvlib file name, so that member is beside the library.
    # "Main.vi" and "../Logger/Main.vi" are relative to the library folder.
    # Split with -split so PowerShell 7 does not skip the separator.
    $lvlibFull = [System.IO.Path]::GetFullPath($LvlibFullPath)
    $separator = [System.IO.Path]::DirectorySeparatorChar
    $segments = @($decoded -split '[\\/]' | Where-Object { $_ -and $_ -ne '.' })
    if ($segments.Count -eq 0) { return $null }
    $libraryDirectory = Split-Path -Parent $lvlibFull
    $folderName = Split-Path -Leaf $libraryDirectory
    $relative = $segments -join $separator
    $fromFile = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($lvlibFull, $relative))
    $fromFolder = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($libraryDirectory, $relative))
    $preferFolder = $segments.Count -eq 0 -or $segments[0] -ne '..' -or (
        $segments.Count -ge 2 -and $segments[1].Equals($folderName, [System.StringComparison]::OrdinalIgnoreCase)
    )
    $preferred = if ($preferFolder) { $fromFolder } else { $fromFile }
    $alternate = if ($preferFolder) { $fromFile } else { $fromFolder }
    if (Test-Path -LiteralPath $preferred) { return $preferred }
    if (Test-Path -LiteralPath $alternate) { return $alternate }
    return $preferred
}

function Get-LvlibMemberPaths {
    param(
        [Parameter(Mandatory)][string]$Workspace,
        [Parameter(Mandatory)][string]$LvlibFullPath
    )

    $members = New-Object System.Collections.Generic.List[string]
    [xml]$document = Get-Content -LiteralPath $LvlibFullPath -Raw
    $lvlibFull = [System.IO.Path]::GetFullPath($LvlibFullPath)
    foreach ($node in @($document.SelectNodes('//Item[@URL]'))) {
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
            elseif (Test-LvlibOwnsNeighborPath -LibraryRelative $relative -MemberRelative $member -ChangedPaths $changed) {
                $selected = $true
            }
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
