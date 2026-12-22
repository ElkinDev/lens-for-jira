# Removes Lens for Jira from this Windows user: stops it, then removes its versions, its own
# Node, the launcher and its log, the Start menu shortcut and the start at sign-in (the Startup
# folder shortcut, and the mark Task Manager keeps on it). Settings, cache, logs and the protected
# token (token.bin) are kept unless LFJ_PURGE=1, which removes the install folder and the data
# folder, %LOCALAPPDATA%\lens-for-jira, which are the same one unless LFJ_INSTALL_ROOT moved it.
# An install folder outside the profile that another account owns or may change is left whole.
#
#   irm https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/uninstall.ps1 | iex
#
# Options are environment variables: LFJ_PURGE=1, LFJ_DRYRUN=1, and LFJ_INSTALL_ROOT and
# LFJ_APPS_DIR as install.ps1 reads them. Pure ASCII with LF line ends.

& {
    $ErrorActionPreference = 'Stop'
    function Test-Flag([string]$Value) { return [bool]($Value -and $Value.Trim() -ne '' -and $Value.Trim() -ne '0') }
    function Or-Default([string]$Value, [string]$Default) { if ($Value -and $Value.Trim() -ne '') { return $Value.Trim() } return $Default }
    function Say([string]$Text) { Write-Host $Text }

    $DryRun = Test-Flag $env:LFJ_DRYRUN
    $Purge = Test-Flag $env:LFJ_PURGE
    $LocalAppData = Or-Default $env:LOCALAPPDATA ([Environment]::GetFolderPath('LocalApplicationData'))
    $Root = Or-Default $env:LFJ_INSTALL_ROOT (Join-Path $LocalAppData 'lens-for-jira')
    # The app keeps its settings, cache, logs and token here whatever the install folder is.
    $Data = Join-Path $LocalAppData 'lens-for-jira'
    $Apps = Or-Default $env:LFJ_APPS_DIR ([Environment]::GetFolderPath('Programs'))
    # The Startup folder under the roaming application data, as the app writes its shortcut there.
    $Roaming = Or-Default $env:APPDATA ([Environment]::GetFolderPath('ApplicationData'))
    $Startup = Join-Path $Roaming 'Microsoft\Windows\Start Menu\Programs\Startup'
    $Approved = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
    $Node = Join-Path $Root 'runtime\node\node.exe'
    $UserHome = Or-Default $env:USERPROFILE ([Environment]::GetFolderPath('UserProfile'))
    $Left = New-Object System.Collections.Generic.List[string]

    # node.exe can still be ending for a moment after the stop below, so a removal it blocks is
    # tried again for 10 seconds; one that still fails is named at the end, and the rest goes on.
    function Remove-Path([string]$Target) {
        if (-not (Test-Path -LiteralPath $Target)) { return }
        if ($DryRun) { Say ('[plan] remove ' + $Target); return }
        for ($try = 1; ; $try++) {
            try { Remove-Item -Recurse -Force -LiteralPath $Target -ErrorAction Stop; break } catch {
                if ($try -lt 20) { Start-Sleep -Milliseconds 500; continue }
                $Left.Add($Target)
                return
            }
        }
        Say ('Removed ' + $Target)
    }

    # The accounts besides this one, SYSTEM and Administrators that own the install folder or that
    # its access list lets in, read as install.ps1 reads them, when it lies outside the profile.
    # Such a folder may hold what another account put there, a junction that Windows PowerShell 5.1
    # would follow while removing it included, so its node.exe is not run and nothing in it is
    # removed (security review I2). A list that cannot be read counts as one that lets others in.
    function Get-Others {
        $full, $mine = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/'), [IO.Path]::GetFullPath($UserHome).TrimEnd('\', '/')
        if ($full -eq $mine -or $full.StartsWith($mine + [IO.Path]::DirectorySeparatorChar, 'OrdinalIgnoreCase') -or -not (Test-Path -LiteralPath $Root)) { return }
        try {
            if ([string](& (Join-Path $env:SystemRoot 'System32\whoami.exe') /user /fo csv /nh) -notmatch '"(S-1-[0-9-]+)"') { return 'an account whoami does not name' }
            $allowed = @($Matches[1], 'SY', 'S-1-5-18', 'BA', 'S-1-5-32-544')
            $sddl = (Get-Acl -LiteralPath $Root).Sddl
        } catch { return 'an access list that could not be read' }
        if ($sddl -cmatch '^O:(S-[0-9-]+|[A-Z]{2})' -and $allowed -notcontains $Matches[1]) { $Matches[1] }
        $dacl = (($sddl -csplit 'D:', 2)[1] -csplit 'S:', 2)[0]
        if (-not $dacl -or $dacl.StartsWith('NO_ACCESS_CONTROL')) { 'no DACL' }
        foreach ($ace in [regex]::Matches($dacl, '\(([^;()]*);([^;()]*);[^;()]*;[^;()]*;[^;()]*;([^;()]+)[^()]*\)')) {
            $type, $flags, $who = $ace.Groups[1].Value, $ace.Groups[2].Value, $ace.Groups[3].Value
            if (@('A', 'OA', 'XA', 'ZA') -ccontains $type -and $allowed -notcontains $who -and -not ($who -in 'CO', 'S-1-3-0' -and $flags.Contains('IO'))) { $who }
        }
    }
    $Others = @(Get-Others)

    # A folder purge may remove: never the profile, the application data folders, a drive, or an
    # install folder another account may change.
    function Test-OwnFolder([string]$Folder) {
        $plain = $Folder.TrimEnd('\', '/')
        $shared = @([Environment]::GetFolderPath('UserProfile'), $LocalAppData, $Roaming) | ForEach-Object { ([string]$_).TrimEnd('\', '/') }
        return ($plain.Length -gt 3) -and ($shared -notcontains $plain) -and -not ($Others.Count -and $Folder -eq $Root)
    }

    if (-not $Others.Count) {
        if (-not $DryRun -and (Test-Path -LiteralPath $Node) -and (Test-Path -LiteralPath (Join-Path $Root 'launcher.mjs'))) {
            & $Node (Join-Path $Root 'launcher.mjs') --stop | Out-Null
            if ($LASTEXITCODE -eq 0) { Say 'Any running copy was stopped.' }
        }
        foreach ($item in @('versions', 'runtime', 'bin', 'launcher.mjs', 'launcher.log', 'current.json', 'update.json', 'update-check.json', 'start-at-login.json', 'open-at-login.json')) {
            Remove-Path (Join-Path $Root $item)
        }
    }
    Remove-Path (Join-Path $Apps 'Lens for Jira.lnk')
    Remove-Path (Join-Path $Startup 'Lens for Jira.lnk')
    if (-not $DryRun) {
        try { Remove-ItemProperty -LiteralPath $Approved -Name 'Lens for Jira.lnk' -ErrorAction Stop } catch { }
    }
    if ($Purge) {
        foreach ($folder in @($Root, $Data) | Select-Object -Unique) {
            if (Test-OwnFolder $folder) { Remove-Path $folder } else { Say ('Skipped ' + $folder + ', which is not the app''s own folder.') }
        }
        if ($env:LFJ_HOME) { Say ('LFJ_HOME names ' + $env:LFJ_HOME + ' as the data folder; remove it by hand if it holds only Lens for Jira data.') }
    } elseif (-not $DryRun -and -not $Others.Count -and (Test-Path -LiteralPath $Root) -and -not (Get-ChildItem -Force -LiteralPath $Root | Select-Object -First 1)) {
        # An install folder apart from the data folder is empty now, and goes too, as uninstall.sh does.
        Remove-Item -Force -LiteralPath $Root -ErrorAction SilentlyContinue
    }
    Say ''
    if ($Others.Count) {
        Say ('Nothing in ' + $Root + ' was removed: other accounts may change it (' + ($Others -join ', ') + '), so it may hold what Lens for Jira did not put there. Look through it, then remove it by hand.')
    } elseif ($Left.Count -gt 0) {
        Say ('These are still in use and were not removed: ' + ($Left -join ', '))
        Say 'Close Lens for Jira, or sign out and in, then run this again.'
    } elseif ($Purge) {
        Say 'Lens for Jira and its data were removed.'
    } else {
        Say 'Lens for Jira was removed. Settings, cache, logs and the protected token are kept; set LFJ_PURGE=1 and run this again to remove them too.'
    }
}
