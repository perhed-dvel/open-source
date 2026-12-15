function Test-ZipPathInsideDirectory {
    param(
        [Parameter(Mandatory)][string]$Parent,
        [Parameter(Mandatory)][string]$Child
    )

    $parentFull = [System.IO.Path]::GetFullPath($Parent).TrimEnd('\', '/')
    $childFull = [System.IO.Path]::GetFullPath($Child).TrimEnd('\', '/')
    $comparison = [System.StringComparison]::OrdinalIgnoreCase
    if ([string]::Equals($parentFull, $childFull, $comparison)) {
        return $true
    }
    foreach ($separator in @([System.IO.Path]::DirectorySeparatorChar, [System.IO.Path]::AltDirectorySeparatorChar)) {
        if ($childFull.StartsWith($parentFull + $separator, $comparison)) {
            return $true
        }
    }
    return $false
}

function Compress-WorkspaceFolder {
    param(
        [Parameter(Mandatory)][string]$SourceDirectory,
        [Parameter(Mandatory)][string]$DestinationPath
    )

    if ([string]::IsNullOrWhiteSpace($SourceDirectory)) {
        throw 'SourceDirectory is required.'
    }
    if ([string]::IsNullOrWhiteSpace($DestinationPath)) {
        throw 'DestinationPath is required.'
    }
    if ([System.IO.Path]::IsPathRooted($SourceDirectory)) {
        throw "SourceDirectory must be relative to the workspace: $SourceDirectory"
    }

    $workspace = [System.IO.Path]::GetFullPath((Get-Location).Path)
    $sourceFull = [System.IO.Path]::GetFullPath((Join-Path $workspace $SourceDirectory))
    if (-not (Test-ZipPathInsideDirectory -Parent $workspace -Child $sourceFull)) {
        throw "SourceDirectory resolves outside the workspace: $SourceDirectory"
    }
    if (-not (Test-Path -LiteralPath $sourceFull -PathType Container)) {
        if (Test-Path -LiteralPath $sourceFull) {
            throw "SourceDirectory is not a directory: $SourceDirectory"
        }
        throw "Source directory not found: $SourceDirectory"
    }

    if ([System.IO.Path]::IsPathRooted($DestinationPath)) {
        $destinationFull = [System.IO.Path]::GetFullPath($DestinationPath)
    } else {
        $destinationFull = [System.IO.Path]::GetFullPath((Join-Path $workspace $DestinationPath))
    }

    if (Test-Path -LiteralPath $destinationFull -PathType Container) {
        $leaf = Split-Path -Leaf $sourceFull
        $destinationFull = [System.IO.Path]::GetFullPath((Join-Path $destinationFull "$leaf.zip"))
    } elseif (-not $destinationFull.EndsWith('.zip', [System.StringComparison]::OrdinalIgnoreCase)) {
        $destinationFull = "$destinationFull.zip"
    }

    if (Test-ZipPathInsideDirectory -Parent $sourceFull -Child $destinationFull) {
        throw "DestinationPath is inside the source directory: $DestinationPath"
    }

    $parent = Split-Path -Parent $destinationFull
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    if (Test-Path -LiteralPath $destinationFull) {
        Remove-Item -LiteralPath $destinationFull -Force
    }

    if (-not ('System.IO.Compression.ZipFile' -as [type])) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
    }
    [System.IO.Compression.ZipFile]::CreateFromDirectory($sourceFull, $destinationFull)
    return $destinationFull
}
