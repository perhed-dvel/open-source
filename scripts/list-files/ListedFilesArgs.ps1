. (Join-Path $PSScriptRoot '..' 'list-changed-files' 'ChangedFilesArgs.ps1')

function Get-ListedFiles {
    param(
        [Parameter(Mandatory)][string]$Workspace,
        [Parameter(Mandatory)][string]$Directory,
        [string]$Extensions = ''
    )

    $workspaceFull = [System.IO.Path]::GetFullPath($Workspace)
    $directoryFull = if ([System.IO.Path]::IsPathRooted($Directory)) {
        [System.IO.Path]::GetFullPath($Directory)
    } else {
        [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($workspaceFull, $Directory))
    }
    if (-not (Test-Path -LiteralPath $directoryFull -PathType Container)) {
        throw "Directory not found: $Directory"
    }
    if ($null -eq (ConvertTo-WorkspaceRelativePath -Workspace $workspaceFull -FullPath $directoryFull)) {
        throw "Directory is outside the workspace: $Directory"
    }

    # Keep the returned list intact. @() turns two extensions into one System.Object[] entry.
    $extensionList = Get-ChangedFileExtensionList -Extensions $Extensions
    $files = New-Object System.Collections.Generic.List[string]
    foreach ($item in @(Get-ChildItem -LiteralPath $directoryFull -Recurse -File)) {
        $relative = ConvertTo-WorkspaceRelativePath -Workspace $workspaceFull -FullPath $item.FullName
        if (-not $relative) { continue }
        if ((@($relative -split '/')) -contains '.git') { continue }
        if (-not (Test-ChangedFileExtension -Path $relative -Extensions $extensionList)) { continue }
        $files.Add($relative)
    }
    $ordered = $files.ToArray()
    [Array]::Sort($ordered, [System.StringComparer]::OrdinalIgnoreCase)
    return @($ordered)
}
