<#
.SYNOPSIS
    Lexit - debloat Amazon Alexa tablets and remove lock screen ads via ADB. No root needed.
    Tested on the Alexa Tablet 8 (2026). Other Alexa tablets running Android with Google Play
    will probably work but are untested. Not for old Fire OS tablets or non-Amazon devices.

.DESCRIPTION
    - Uninstalls unneeded Amazon/Google apps for the active user (pm uninstall --user N, reversible).
    - Disables Amazon telemetry, ad and migration services (pm disable-user, reversible).
    - Turns off lock screen ads (global settings LOCKSCREEN_AD_ENABLED and com.amazon.systemui.kso.mode).
    - Disables the Amazon keyboard ONLY if Gboard is already the default keyboard.

    Every change can be undone with -Revert.

.PARAMETER Revert
    Undo everything this script changes.

.PARAMETER Extra
    Also disable optional extras: Kindle leftovers, Miracast and the Amazon Appstore.

.PARAMETER DryRun
    Print the commands without running them.

.PARAMETER Version
    Print the Lexit version and exit.

.PARAMETER Serial
    ADB serial or IP:port of the tablet, if more than one device is connected.

.EXAMPLE
    .\Lexit.ps1
    .\Lexit.ps1 -Extra
    .\Lexit.ps1 -DryRun
    .\Lexit.ps1 -Revert
#>

[CmdletBinding()]
param(
    [switch]$Revert,
    [switch]$Extra,
    [switch]$DryRun,
    [string]$Serial,
    [switch]$Version
)

$LexitVersion = '0.3.0'

if ($Version) { Write-Host "Lexit $LexitVersion"; exit 0 }

# 'Continue': with 'Stop', Windows PowerShell 5.1 throws on any adb stderr output.
$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------- package lists

# Uninstalled for the active user (the APK stays on the system, restorable).
$UninstallPackages = @(
    'com.amazon.tahoe',                        # Amazon Kids
    'com.amazon.tahoe.grownups',               # Amazon Kids parent dashboard
    'com.amazon.cloud9.kids',                  # Kids browser
    'com.amazon.cloud9',                       # Silk browser
    'com.amazon.mp3',                          # Amazon Music
    'com.amazon.avod',                         # Prime Video
    'com.amazon.clouddrive.photos',            # Amazon Photos
    'com.amazon.dags.tableteducation',         # Tips / tutorials
    'com.amazon.csapp',                        # Customer service app
    'com.amazon.alexa.calendar.app',           # Alexa calendar
    'com.amazon.kindle',                       # Kindle
    'com.audible.application.kindle',          # Audible
    'com.google.android.apps.youtube.kids',    # YouTube Kids
    'com.google.android.apps.youtube.music',   # YouTube Music
    'com.google.android.apps.tachyon'          # Google Meet
)

# Disabled for the active user.
$DisablePackages = @(
    'com.amazon.kindle.kso',                   # Special offers (ads)
    'com.amazon.adidmanager',                  # Amazon advertising ID
    'com.amazon.client.metrics',               # Telemetry
    'com.amazon.metrics',                      # Telemetry
    'com.amazon.device.logmanager',            # Log upload
    'com.amazon.tablet.chameleon'              # Fire OS -> Play migration tool
)

# Disabled for system user 0 (runs in the background even if you never use it).
$DisablePackagesUser0 = @(
    'com.amazon.client.metrics'
)

# Only with -Extra.
$ExtraDisablePackages = @(
    'com.amazon.ods.kindleconnect',            # Kindle leftover
    'com.amazon.kindle.magpie',                # Kindle leftover
    'com.amazon.miracast.source',              # Screen mirroring to TV
    'com.amazon.venezia'                       # Amazon Appstore
)

# Only if Gboard is the default keyboard.
$AmazonKeyboard = 'com.amazon.firekeyboard'
$GboardImePrefix = 'com.google.android.inputmethod.latin/'

# Global settings that control lock screen ads: name = value that turns ads OFF.
$AdSettings = [ordered]@{
    'LOCKSCREEN_AD_ENABLED'        = '0'
    'com.amazon.systemui.kso.mode' = '0'
}
$AdSettingsDefault = '1'

# ---------------------------------------------------------------- helpers

$script:Ok = 0; $script:Skipped = 0; $script:Failed = 0

function Invoke-Adb {
    param([string[]]$AdbArgs)
    $full = @()
    if ($Serial) { $full += @('-s', $Serial) }
    $full += $AdbArgs
    if ($DryRun) {
        Write-Host "  [dry-run] adb $($full -join ' ')" -ForegroundColor DarkGray
        return 'Success'
    }
    $out = & adb @full 2>&1 | Out-String
    return $out.Trim()
}

function Write-Result {
    param([string]$Package, [string]$Output, [string[]]$OkPatterns, [string[]]$SkipPatterns)
    foreach ($p in $OkPatterns) {
        if ($Output -match $p) { Write-Host "  [OK]   $Package" -ForegroundColor Green; $script:Ok++; return }
    }
    foreach ($p in $SkipPatterns) {
        if ($Output -match $p) { Write-Host "  [SKIP] $Package  ($Output)" -ForegroundColor DarkYellow; $script:Skipped++; return }
    }
    Write-Host "  [FAIL] $Package  ($Output)" -ForegroundColor Red
    $script:Failed++
}

function Uninstall-Pkg($pkg, $user) {
    $o = Invoke-Adb 'shell','pm','uninstall','--user',$user,$pkg
    Write-Result $pkg $o @('Success') @('not installed', 'Unknown package')
}
function Restore-Pkg($pkg, $user) {
    $o = Invoke-Adb 'shell','cmd','package','install-existing','--user',$user,$pkg
    Write-Result $pkg $o @('installed for user', 'Success') @('doesn''t exist', 'not found', 'Unknown package')
}
function Disable-Pkg($pkg, $user) {
    $o = Invoke-Adb 'shell','pm','disable-user','--user',$user,$pkg
    Write-Result $pkg $o @('disabled-user', 'Success') @('Unknown package', 'not found')
}
function Enable-Pkg($pkg, $user) {
    $o = Invoke-Adb 'shell','pm','enable','--user',$user,$pkg
    Write-Result $pkg $o @('new state: enabled', 'Success') @('Unknown package', 'not found')
}

# ---------------------------------------------------------------- pre-flight

Write-Host ''
Write-Host "=== Lexit $LexitVersion - Alexa tablet cleanup ===" -ForegroundColor Cyan
Write-Host 'Not affiliated with Amazon. Use at your own risk - see the Legal notice in README.md.' -ForegroundColor DarkGray
if ($DryRun) { Write-Host 'Dry run: nothing will be changed.' -ForegroundColor Yellow }

if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    Write-Host 'adb was not found. Install it with:  winget install Google.PlatformTools' -ForegroundColor Red
    Write-Host 'then close and reopen PowerShell.' -ForegroundColor Red
    exit 1
}

$devices = (& adb devices 2>$null) | Select-Object -Skip 1 | Where-Object { $_ -match '\S' }
$ready = @($devices | Where-Object { $_ -match "`tdevice$" })
$unauth = @($devices | Where-Object { $_ -match 'unauthorized' })

if ($unauth.Count -gt 0) {
    Write-Host 'The tablet is connected but NOT authorized. Accept the "Allow USB debugging" prompt on the tablet (tick "Always allow") and run the script again.' -ForegroundColor Red
    exit 1
}
if ($ready.Count -eq 0) {
    Write-Host 'No device found. Check the cable / wireless connection and run "adb devices".' -ForegroundColor Red
    exit 1
}
if ($ready.Count -gt 1 -and -not $Serial) {
    Write-Host 'More than one device is connected. Unplug one, or pass -Serial <serial or IP:port>:' -ForegroundColor Red
    $ready | ForEach-Object { Write-Host "  $_" }
    exit 1
}

function Get-Adb {
    # Read-only query that always runs, even in -DryRun.
    param([string[]]$AdbArgs)
    $full = @()
    if ($Serial) { $full += @('-s', $Serial) }
    $full += $AdbArgs
    return (& adb @full 2>$null | Out-String).Trim()
}

$model = Get-Adb 'shell','getprop','ro.product.model'
$user = Get-Adb 'shell','am','get-current-user'
if ($user -notmatch '^\d+$') {
    Write-Host "Could not read the active user ($user)." -ForegroundColor Red
    exit 1
}
Write-Host "Device: $model    Active user: $user"
if ($model -notmatch 'Alexa|Tablet|KF') {
    Write-Host "Warning: this does not look like an Amazon Alexa tablet ($model). Lexit only targets Amazon packages." -ForegroundColor Yellow
    $answer = Read-Host 'Continue anyway? (y/N)'
    if ($answer -ne 'y') { exit 1 }
}

# ---------------------------------------------------------------- revert / cleanup

if ($Revert) {
    Write-Host "`n-- Restoring uninstalled apps" -ForegroundColor Cyan
    foreach ($p in $UninstallPackages) { Restore-Pkg $p $user }

    Write-Host "`n-- Re-enabling packages" -ForegroundColor Cyan
    foreach ($p in ($DisablePackages + $ExtraDisablePackages + $AmazonKeyboard)) { Enable-Pkg $p $user }
    foreach ($p in $DisablePackagesUser0) { Enable-Pkg $p 0 }

    Write-Host "`n-- Restoring lock screen ad settings" -ForegroundColor Cyan
    foreach ($k in $AdSettings.Keys) {
        Invoke-Adb 'shell','settings','put','global',$k,$AdSettingsDefault | Out-Null
        Write-Host "  [OK]   $k = $AdSettingsDefault" -ForegroundColor Green
    }
}
else {
    Write-Host "`n-- Uninstalling apps for user $user" -ForegroundColor Cyan
    foreach ($p in $UninstallPackages) { Uninstall-Pkg $p $user }

    Write-Host "`n-- Disabling Amazon services for user $user" -ForegroundColor Cyan
    foreach ($p in $DisablePackages) { Disable-Pkg $p $user }

    Write-Host "`n-- Disabling telemetry for system user 0" -ForegroundColor Cyan
    foreach ($p in $DisablePackagesUser0) { Disable-Pkg $p 0 }

    if ($Extra) {
        Write-Host "`n-- Extra: disabling optional packages" -ForegroundColor Cyan
        foreach ($p in $ExtraDisablePackages) { Disable-Pkg $p $user }
    }

    Write-Host "`n-- Turning off lock screen ads" -ForegroundColor Cyan
    foreach ($k in $AdSettings.Keys) {
        Invoke-Adb 'shell','settings','put','global',$k,$AdSettings[$k] | Out-Null
        $now = if ($DryRun) { $AdSettings[$k] } else { Get-Adb 'shell','settings','get','global',$k }
        if ($now -eq $AdSettings[$k]) { Write-Host "  [OK]   $k = $now" -ForegroundColor Green; $script:Ok++ }
        else { Write-Host "  [FAIL] $k = $now" -ForegroundColor Red; $script:Failed++ }
    }

    Write-Host "`n-- Amazon keyboard" -ForegroundColor Cyan
    $ime = Get-Adb 'shell','settings','get','--user',$user,'secure','default_input_method'
    if ($DryRun -or $ime.StartsWith($GboardImePrefix)) {
        Disable-Pkg $AmazonKeyboard $user
    }
    else {
        Write-Host "  [SKIP] Gboard is not the default keyboard (current: $ime)." -ForegroundColor DarkYellow
        Write-Host '         Install Gboard, set it as default, then run the script again.' -ForegroundColor DarkYellow
        $script:Skipped++
    }
}

# ---------------------------------------------------------------- summary

Write-Host ''
Write-Host "Done.  OK: $($script:Ok)   Skipped: $($script:Skipped)   Failed: $($script:Failed)" -ForegroundColor Cyan
Write-Host 'Skipped usually means the app was already removed or does not exist on this firmware.'

if (-not $DryRun) {
    $reboot = Read-Host "`nReboot the tablet now? (Y/n)"
    if ($reboot -ne 'n') {
        Invoke-Adb 'reboot' | Out-Null
        Write-Host 'Rebooting. If you were connected over Wi-Fi, reconnect with "adb connect IP:PORT" (the port changes after a reboot).'
    }
}
