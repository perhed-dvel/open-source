function Get-ViaReportCount {
    param(
        [Parameter(Mandatory)][string]$Html,
        [Parameter(Mandatory)][string]$Label
    )
    $pattern = [regex]::Escape($Label) + '</td><td>([0-9]+)'
    $match = [regex]::Match($Html, $pattern)
    if ($match.Success) {
        return [int]$match.Groups[1].Value
    }
    return 0
}

function Get-ViaReportMarkdown {
    param(
        [Parameter(Mandatory)][string]$Html
    )

    $counts = [ordered]@{
        'VIs analyzed'    = Get-ViaReportCount -Html $Html -Label 'VIs Analyzed'
        'Total tests'     = Get-ViaReportCount -Html $Html -Label 'Total Tests Run'
        'Passed'          = Get-ViaReportCount -Html $Html -Label 'Passed Tests'
        'Failed'          = Get-ViaReportCount -Html $Html -Label 'Failed Tests'
        'Skipped'         = Get-ViaReportCount -Html $Html -Label 'Skipped Tests'
        'VI not loadable' = Get-ViaReportCount -Html $Html -Label 'VI not loadable'
    }

    $lines = @('## VI Analyzer', '')
    $lines += '| Result | Count |'
    $lines += '| --- | ---: |'
    foreach ($name in $counts.Keys) {
        $lines += "| $name | $($counts[$name]) |"
    }

    $failed = $counts['Failed']
    if ($failed -gt 0 -and $Html -match '(?s)<a name="fail">Failed Tests(.*?)(?:<a name="err">|$)') {
        $section = $Matches[1]
        $lines += ''
        $lines += '### Failed tests'
        $viName = ''
        $shown = 0
        foreach ($row in [regex]::Matches($section, '<b>([^<]+\.vi)</b>|<tr><td>([^<]+)</td><td>([^<]+)</td></tr>')) {
            if ($row.Groups[1].Success) {
                $viName = $row.Groups[1].Value
                continue
            }
            if ($shown -ge 30) {
                $lines += ''
                $lines += 'Further failures are in the HTML artifact.'
                break
            }
            $testName = $row.Groups[2].Value
            $message = $row.Groups[3].Value
            $lines += "- **${viName}** ${testName}: ${message}"
            $shown++
        }
    }

    $lines += ''
    $lines += 'The HTML report is uploaded as the `vi-analyzer-report` artifact.'
    return ($lines -join "`n")
}
