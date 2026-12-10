<#
.SYNOPSIS
    Mass compile a directory with LabVIEWCLI inside a Windows LabVIEW container.

.NOTES
    [REQ-046] Mass compile a workspace directory inside the Windows LabVIEW container.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$MinimumSupportedLVVersion,

    [Parameter(Mandatory = $true)]
    [string]$SupportedBitness,

    [Parameter(Mandatory = $true)]
    [string]$DirectoryToCompile,

    [Parameter(Mandatory = $false)]
    [string]$MassCompileLogFile = '',

    [Parameter(Mandatory = $false)]
    [int]$NumOfVIsToCache = -1,

    [Parameter(Mandatory = $false)]
    [string]$DockerImage = 'nationalinstruments/labview',

    [Parameter(Mandatory = $false)]
    [string]$ImageTag = '2026q1-windows',

    [Parameter(Mandatory = $false)]
    [switch]$SkipPullIfPresent
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot '..' 'labview-cli-docker' 'WindowsContainer.ps1')

try {
    $labviewPath = Get-ContainerLabVIEWExecutable -Version $MinimumSupportedLVVersion -Bitness $SupportedBitness
    $containerDirectory = ConvertTo-ContainerWorkspacePath -RelativePath $DirectoryToCompile
    Write-Information "Mass compile directory: $containerDirectory" -InformationAction Continue

    $argumentList = @()
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'LabVIEWPath' -Value $labviewPath
    $argumentList += ConvertTo-QuotedContainerArgument -Name 'DirectoryToCompile' -Value $containerDirectory
    if (-not [string]::IsNullOrWhiteSpace($MassCompileLogFile)) {
        $containerLog = ConvertTo-ContainerWorkspacePath -RelativePath $MassCompileLogFile
        $argumentList += ConvertTo-QuotedContainerArgument -Name 'MassCompileLogFile' -Value $containerLog
    }
    if ($NumOfVIsToCache -ge 0) {
        $argumentList += ConvertTo-QuotedContainerArgument -Name 'NumOfVIsToCache' -Value "$NumOfVIsToCache"
    }

    Invoke-WindowsContainerScript `
        -DockerImage $DockerImage `
        -ImageTag $ImageTag `
        -InnerScriptDirectory $PSScriptRoot `
        -InnerScriptName 'mass-compile-inner.ps1' `
        -ArgumentList $argumentList `
        -SkipPullIfPresent:$SkipPullIfPresent

    Write-Information 'Mass compile succeeded' -InformationAction Continue
    exit 0
}
catch {
    Write-Error "MassCompile failed: $_"
    exit 1
}
