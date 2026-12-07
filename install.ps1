#Requires -Version 5.1
<#
.SYNOPSIS
    Installs the PowerShell profile and fastfetch configuration on Windows.
.DESCRIPTION
    Copies files (symlinks need elevation on Windows) and moves any existing
    file aside as <name>.bak.<timestamp>. The fastfetch config goes to
    C:\ProgramData\fastfetch and therefore needs an elevated shell; it is
    skipped with a warning otherwise.
.PARAMETER DryRun
    Show what would happen without changing anything.
.EXAMPLE
    .\install.ps1 -DryRun
#>
[CmdletBinding()]
param([switch]$DryRun)

$ErrorActionPreference = 'Stop'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

function Install-File {
    param([string]$Source, [string]$Destination)

    if (-not (Test-Path -LiteralPath $Source)) {
        Write-Warning "Missing in repository: $Source"
        return
    }
    if ($DryRun) {
        Write-Host "   [dry-run] $Source -> $Destination"
        return
    }
    $parent = Split-Path -Parent $Destination
    if (-not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    if (Test-Path -LiteralPath $Destination) {
        $backup = "$Destination.bak.$stamp"
        Move-Item -LiteralPath $Destination -Destination $backup
        Write-Host "==> Moved existing file to $backup"
    }
    Copy-Item -LiteralPath $Source -Destination $Destination
    Write-Host "[ok] $Destination"
}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

Write-Host '==> Installing PowerShell profile'
Install-File (Join-Path $PSScriptRoot 'powershell\Microsoft.PowerShell_profile.ps1') $PROFILE

Write-Host '==> Installing fastfetch configuration'
if ($isAdmin -or $DryRun) {
    Install-File (Join-Path $PSScriptRoot 'fastfetch\Windows\config.jsonc') 'C:\ProgramData\fastfetch\config.jsonc'
} else {
    Write-Warning 'Not elevated: skipped fastfetch. Re-run from an Administrator PowerShell to install it.'
}

Write-Host '==> Done. Open a new terminal to apply the changes.'
