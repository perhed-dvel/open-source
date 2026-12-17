<#
.SYNOPSIS
    Build every listed project in one container against one LabVIEW process.

.DESCRIPTION
    [REQ-050] Start LabVIEW once on port 3363 and call build-spec.ps1 for each project.

.NOTES
    This script runs inside the Windows container under Windows PowerShell 5.1.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$LabVIEWPath,

    [Parameter(Mandatory = $true)]
    [string]$ProjectsFile,

    [Parameter(Mandatory = $false)]
    [string]$TargetName = '',

    [Parameter(Mandatory = $false)]
    [string]$Version = '',

    [Parameter(Mandatory = $false)]
    [int]$PortNumber = 3363,

    [Parameter(Mandatory = $false)]
    [int]$StartupTimeoutSeconds = 180
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Set-LabVIEWIniValue {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Value
    )
    $encoding = New-Object System.Text.UTF8Encoding $false
    $newline = "`r`n"
    $lines = @()
    if (Test-Path $Path) {
        $reader = $null
        try {
            $fileStream = New-Object System.IO.FileStream(
                $Path,
                [System.IO.FileMode]::Open,
                [System.IO.FileAccess]::Read,
                [System.IO.FileShare]::ReadWrite)
            $reader = New-Object System.IO.StreamReader($fileStream, $true)
            $text = $reader.ReadToEnd()
            if ($text.Contains("`r`n")) {
                $newline = "`r`n"
            } elseif ($text.Contains("`n")) {
                $newline = "`n"
            }
            $detected = $reader.CurrentEncoding
            if ($detected -is [System.Text.UTF8Encoding]) {
                $encoding = New-Object System.Text.UTF8Encoding $false
            } else {
                $encoding = $detected
            }
        } finally {
            if ($null -ne $reader) { $reader.Dispose() }
        }
        $lines = @($text -split "`r`n|`n", -1)
        if ($lines.Length -gt 1 -and $lines[$lines.Length - 1] -eq '') {
            $lines = @($lines[0..($lines.Length - 2)])
        }
    }
    $pattern = '^\s*' + [regex]::Escape($Name) + '\s*='
    $updated = $false
    $result = @()
    foreach ($line in $lines) {
        if ($line -match $pattern) {
            $result += "$Name=$Value"
            $updated = $true
        } else {
            $result += $line
        }
    }
    if (-not $updated) {
        $result += "$Name=$Value"
    }
    $writer = $null
    try {
        $writer = New-Object System.IO.StreamWriter($Path, $false, $encoding)
        $writer.Write(($result -join $newline) + $newline)
    } finally {
        if ($null -ne $writer) { $writer.Dispose() }
    }
}

function Wait-TcpPort {
    param(
        [Parameter(Mandatory)][int]$Port,
        [Parameter(Mandatory)][int]$TimeoutSeconds
    )
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    do {
        $client = New-Object System.Net.Sockets.TcpClient
        try {
            $client.Connect('127.0.0.1', $Port)
            return
        } catch {
            Start-Sleep -Seconds 2
        } finally {
            $client.Close()
        }
    } while ((Get-Date) -lt $deadline)
    throw "LabVIEW did not listen on port $Port within $TimeoutSeconds seconds."
}

$iniPath = Join-Path (Split-Path -Parent $LabVIEWPath) 'LabVIEW.ini'
try {
    Set-LabVIEWIniValue -Path $iniPath -Name 'server.tcp.enabled' -Value 'TRUE'
    Set-LabVIEWIniValue -Path $iniPath -Name 'server.tcp.port' -Value "$PortNumber"
    Set-LabVIEWIniValue -Path $iniPath -Name 'server.tcp.access' -Value '+127.0.0.1;+localhost;+*'

    Write-Host "Starting LabVIEW: $LabVIEWPath"
    Start-Process -FilePath $LabVIEWPath -WorkingDirectory (Split-Path -Parent $LabVIEWPath) -WindowStyle Hidden
    Wait-TcpPort -Port $PortNumber -TimeoutSeconds $StartupTimeoutSeconds
    Write-Host "LabVIEW is listening on port $PortNumber"

    $buildScript = Join-Path $PSScriptRoot 'build-spec.ps1'
    if (-not (Test-Path $buildScript)) {
        throw "Build script not found: $buildScript"
    }
    $projects = @(Get-Content -Path $ProjectsFile)
    foreach ($project in $projects) {
        $relativePath = $project.Trim()
        if (-not $relativePath) { continue }
        $containerProject = Join-Path 'C:\workspace' $relativePath
        Write-Host "=== Building all specifications in $containerProject ==="
        $argumentList = @(
            '-NoProfile', '-File', $buildScript,
            '-LabVIEWPath', $LabVIEWPath,
            '-ProjectPath', $containerProject
        )
        if (-not [string]::IsNullOrWhiteSpace($TargetName)) {
            $argumentList += '-TargetName', $TargetName
        }
        if (-not [string]::IsNullOrWhiteSpace($Version)) {
            $argumentList += '-Version', $Version
        }
        & powershell.exe @argumentList
        if ($LASTEXITCODE -ne 0) {
            throw "Build failed for $relativePath (exit code: $LASTEXITCODE)"
        }
    }
    Write-Host 'All project builds succeeded'
    exit 0
}
catch {
    Write-Error "BuildSpecMulti failed: $_"
    exit 1
}
finally {
    Get-Process -Name LabVIEW -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
