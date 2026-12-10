function Get-LabVIEWDiffGroups {
    param(
        [string[]]$NameStatusLines
    )

    $modified = @()
    $added = @()
    $deleted = @()
    $extensions = @('.vi', '.ctl', '.vit')

    foreach ($line in @($NameStatusLines)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $parts = $line -split "`t"
        if ($parts.Count -lt 2) { continue }
        $code = $parts[0].Substring(0, 1).ToUpperInvariant()

        if ($code -eq 'R' -and $parts.Count -ge 3) {
            $basePath = $parts[1]
            $path = $parts[2]
            if (Test-LabVIEWSourceFile -Path $path -Extensions $extensions) {
                $modified += [pscustomobject]@{ Path = $path; BasePath = $basePath }
            }
            continue
        }

        $path = $parts[1]
        if (-not (Test-LabVIEWSourceFile -Path $path -Extensions $extensions)) { continue }
        switch ($code) {
            'M' { $modified += [pscustomobject]@{ Path = $path; BasePath = $path } }
            'A' { $added += $path }
            'D' { $deleted += $path }
            'C' { $added += $path }
        }
    }

    return [pscustomobject]@{
        Modified = @($modified)
        Added    = @($added)
        Deleted  = @($deleted)
    }
}

function Test-LabVIEWSourceFile {
    param(
        [Parameter(Mandatory)][string]$Path,
        [string[]]$Extensions = @('.vi', '.ctl', '.vit')
    )
    $extension = [System.IO.Path]::GetExtension($Path)
    foreach ($candidate in $Extensions) {
        if ([string]::Equals($extension, $candidate, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Get-ComparisonReportFileName {
    param(
        [Parameter(Mandatory)][string]$RelativePath
    )
    $flat = $RelativePath -replace '[\\/]', '_'
    return [System.IO.Path]::ChangeExtension($flat, '.html')
}

function Get-CreateComparisonReportArguments {
    param(
        [Parameter(Mandatory)][string]$LabVIEWPath,
        [Parameter(Mandatory)][string]$Vi1,
        [Parameter(Mandatory)][string]$Vi2,
        [Parameter(Mandatory)][string]$ReportPath,
        [string]$ReportType = 'HTMLSingleFile'
    )

    $cli = @(
        '-OperationName', 'CreateComparisonReport',
        '-vi1', $Vi1,
        '-vi2', $Vi2,
        '-reportType', $ReportType,
        '-reportPath', $ReportPath,
        '-o',
        '-c',
        '-d',
        '-LabVIEWPath', $LabVIEWPath,
        '-Headless'
    )
    return ,$cli
}

function Test-ComparisonReportHasDifferences {
    param(
        [Parameter(Mandatory)][string]$Content
    )

    $counted = [regex]::Match($Content, '(?i)(?:number of differences|differences found)\D{0,40}(\d+)')
    if ($counted.Success) {
        return [int]$counted.Groups[1].Value -gt 0
    }
    if ($Content -match '(?i)no differences') {
        return $false
    }
    if ($Content -match '(?i)\bdifferences?\b') {
        return $true
    }
    return $false
}

function Get-ComparisonSummaryMarkdown {
    param(
        [object[]]$Modified,
        [string[]]$Added,
        [string[]]$Deleted
    )

    $lines = @('## VI comparison', '')
    if (@($Modified).Count -eq 0 -and @($Added).Count -eq 0 -and @($Deleted).Count -eq 0) {
        $lines += 'No changed `.vi`, `.ctl`, or `.vit` files.'
        return ($lines -join "`n")
    }

    $lines += '| File | Result |'
    $lines += '| --- | --- |'
    foreach ($item in @($Modified)) {
        $result = $item.Result
        if ($item.Report) {
            $result = "$result ($($item.Report))"
        }
        $lines += "| $($item.Path) | $result |"
    }
    foreach ($path in @($Added)) {
        $lines += "| $path | added, not compared |"
    }
    foreach ($path in @($Deleted)) {
        $lines += "| $path | deleted, not compared |"
    }
    $lines += ''
    $lines += 'HTML reports are uploaded as the `vi-comparison-reports` artifact.'
    return ($lines -join "`n")
}
