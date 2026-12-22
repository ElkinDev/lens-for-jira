# Lens for Jira for Windows. Installs the latest release for this user, with its own copy of Node,
# so nothing needs to be installed first and nothing asks for an administrator. Run it again to
# update: settings, data and the protected token are kept. The first install also starts Lens
# when you sign in, hidden and with no browser, so the Start menu shortcut opens it at once;
# Settings turns it off, and a later run keeps it as you left it.
#
#   irm https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/install.ps1 | iex
#
# It runs as a file and as text piped into PowerShell, so its options are environment variables:
#   LFJ_DRYRUN=1          print the plan and change nothing
#   LFJ_NOSTART=1         do not start the app at the end
#   LFJ_NO_AUTO_UPDATE=1  turn the check for new versions off
#   LFJ_VERSION           install that release instead of the latest; an older one than the installed
#                         one needs LFJ_ALLOW_DOWNGRADE=1, and the updater never offers the one left again
# Nothing is read over plain http, and a key, a Node or its pins from elsewhere only from a folder on disk:
#   LFJ_RELEASE_BASE      where releases are read (default https://github.com/ElkinDev/lens-for-jira/releases);
#                         a folder written by npm run release works as a file: URL
#   LFJ_NODE_DIST         where Node is downloaded: https://nodejs.org/dist, or a file: URL
#   LFJ_NODE_PINS         the Node version and zip sums to take (node-sha256.txt beside this file on GitHub)
#   LFJ_INSTALL_ROOT      the install folder (default %LOCALAPPDATA%\lens-for-jira), kept yours alone
#   LFJ_APPS_DIR          the folder of the Start menu shortcut
#   LFJ_RELEASE_KEY       the public key a manifest must verify against, for a test release on disk
# The file is pure ASCII with LF line ends, which Windows PowerShell 5.1 reads as it is.

& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $PublicKey = 'oxncjKxRSN7xA-rMjsJBJG05c0OHV_aF1vmHht7dVqA'

    function Test-Flag([string]$Value) { return [bool]($Value -and $Value.Trim() -ne '' -and $Value.Trim() -ne '0') }
    function Or-Default([string]$Value, [string]$Default) { if ($Value -and $Value.Trim() -ne '') { return $Value.Trim() } return $Default }
    function Say([string]$Text) { Write-Host $Text }

    $DryRun = Test-Flag $env:LFJ_DRYRUN
    $Base = Or-Default $env:LFJ_RELEASE_BASE 'https://github.com/ElkinDev/lens-for-jira/releases'
    $NodeDist = Or-Default $env:LFJ_NODE_DIST 'https://nodejs.org/dist'
    $Pins = Or-Default $env:LFJ_NODE_PINS 'https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/node-sha256.txt'
    $Key = Or-Default $env:LFJ_RELEASE_KEY $PublicKey
    $Root = Or-Default $env:LFJ_INSTALL_ROOT (Join-Path (Or-Default $env:LOCALAPPDATA ([Environment]::GetFolderPath('LocalApplicationData'))) 'lens-for-jira')
    $Apps = Or-Default $env:LFJ_APPS_DIR ([Environment]::GetFolderPath('Programs'))
    $Release = if ($asked = Or-Default $env:LFJ_VERSION '') { "$Base/download/v$asked" } else { "$Base/latest/download" }
    $Machine = Or-Default $env:PROCESSOR_ARCHITEW6432 $env:PROCESSOR_ARCHITECTURE
    # Node has no 32-bit Windows build since version 23, so x86 is refused as install.sh refuses one.
    $Arch = if ($Machine -eq 'ARM64') { 'arm64' } elseif ($Machine -eq 'x86') { '' } else { 'x64' }
    $Node = Join-Path $Root 'runtime\node\node.exe'
    $Tar = Join-Path $env:SystemRoot 'System32\tar.exe'
    $UserHome = Or-Default $env:USERPROFILE ([Environment]::GetFolderPath('UserProfile'))
    $Startup = Join-Path (Or-Default $env:APPDATA ([Environment]::GetFolderPath('ApplicationData'))) 'Microsoft\Windows\Start Menu\Programs\Startup'

    # Over the network only https, redirects included, at the TLS 1.2 Invoke-Install sets, as
    # install.sh's curl reads, and nothing past 300 MB (security review M4, M12). The system's proxy
    # applies, as it does to irm. A file: URL is taken as the first one only, and has no status.
    function Get-File([string]$Url, [string]$Out) {
        $from, $schemes, $file, $total = $Url, @('https', 'file'), $null, 0
        try {
            for ($hop = 0; ; $hop++) {
                if ($hop -gt 5 -or $schemes -notcontains ([Uri]$Url).Scheme) { throw ('it leads to ' + $Url) }
                $request, $schemes = [Net.WebRequest]::Create($Url), @('https')
                if ($request -is [Net.HttpWebRequest]) { $request.AllowAutoRedirect = $false }
                $response = $request.GetResponse()
                if ([int]$response.StatusCode -lt 300 -or [int]$response.StatusCode -gt 399) { break }
                $Url = [Uri]::new([Uri]$Url, $response.Headers['Location']).AbsoluteUri; $response.Close()
            }
            try {
                $in, $file, $buffer = $response.GetResponseStream(), [IO.File]::Create($Out), [byte[]]::new(1MB)
                while (($n = $in.Read($buffer, 0, $buffer.Length)) -gt 0) {
                    if (($total += $n) -gt 300MB -or $response.ContentLength -gt 300MB) { throw 'it passes 300 MB' }
                    $file.Write($buffer, 0, $n)
                }
            } finally { if ($file) { $file.Close() }; $response.Close() }
        } catch {
            throw [System.IO.IOException]::new('could not download ' + $from + ' (' + $_.Exception.GetBaseException().Message + ')')
        }
    }

    # A folder outside the profile lacks the profile's access list: one made under C:\ lets every account
    # change it, and so replace node.exe (security review I2). A root another account owns or may enter is
    # refused, and so is one under a folder another account may change, which it could rename away to put
    # its own in place. A new root's first missing folder is set to this user, SYSTEM and Administrators,
    # inheritance removed, before anything is written in it, then read again, and goes if either fails.
    function Protect-Root {
        $full, $mine = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/'), [IO.Path]::GetFullPath($UserHome).TrimEnd('\', '/')
        if ($full -eq $mine -or $full.StartsWith($mine + [IO.Path]::DirectorySeparatorChar, 'OrdinalIgnoreCase')) { return }
        if ([string](& (Join-Path $env:SystemRoot 'System32\whoami.exe') /user /fo csv /nh) -notmatch '"(S-1-[0-9-]+)"') { throw 'whoami named no SID for this user.' }
        $allowed = @($Matches[1], 'SY', 'S-1-5-18', 'BA', 'S-1-5-32-544')
        # Above the root TrustedInstaller, which owns C:\, counts as the SYSTEM its service runs as.
        $above = $allowed + 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'
        for ($up = [IO.Path]::GetDirectoryName($full); $up; $up = [IO.Path]::GetDirectoryName($up)) {
            $others = if (Test-Path -LiteralPath $up) { @(Get-Others $up $above $true) -join ', ' }
            if ($others) { throw ($up + ' lets other accounts change it (' + $others + '), so one could put its own folder in place of ' + $Root + '. Name a folder in LFJ_INSTALL_ROOT under folders that are yours alone.') }
        }
        if (-not (Test-Path -LiteralPath $Root)) {
            for ($top = $Root; -not (Test-Path -LiteralPath (Split-Path $top -Parent)); $top = Split-Path $top -Parent) { }
            $null = New-Item -ItemType Directory -Path $top
            & (Join-Path $env:SystemRoot 'System32\icacls.exe') $top /inheritance:r /grant:r ('*' + $allowed[0] + ':(OI)(CI)F') '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
            # Anything another account put in it or kept on it first is refused too; only an empty folder goes.
            if ($LASTEXITCODE -ne 0 -or (Get-ChildItem -Force -LiteralPath $top) -or @(Get-Others $top $allowed $false)) { try { [IO.Directory]::Delete($top) } catch { }; throw ('the access list of ' + $top + ' could not be made yours alone.') }
            $null = New-Item -ItemType Directory -Force -Path $Root
        }
        if ($others = @(Get-Others $Root $allowed $false) -join ', ') { throw ($Root + ' lets other accounts in (' + $others + '). Remove it, or name a new folder in LFJ_INSTALL_ROOT.') }
    }

    # The accounts beyond $Allowed that own a folder or that its list lets in, read as data-root.ts reads it:
    # on the root any right but an inherit-only creator-owner entry, $Above it only a right to change it, and
    # on the drive, where C:\ lets every account add a folder, only one over what it holds or over its list.
    function Get-Others([string]$Path, [string[]]$Allowed, [bool]$Above) {
        $sddl = (Get-Acl -LiteralPath $Path).Sddl
        if ($sddl -cmatch '^O:(S-[0-9-]+|[A-Z]{2})' -and $Allowed -notcontains $Matches[1]) { $Matches[1] }
        $dacl = (($sddl -csplit 'D:', 2)[1] -csplit 'S:', 2)[0]
        if (-not $dacl -or $dacl.StartsWith('NO_ACCESS_CONTROL')) { 'no DACL' }
        $mask, $names = if ($Path -ne [IO.Path]::GetPathRoot($Path)) { 0x500D0046, 'GA|GW|FA|FW|SD|WD|WO|DT|DC|LC' } else { 0x100C0040, 'GA|FA|WD|WO|DT' }
        foreach ($ace in [regex]::Matches($dacl, '\(([^;()]*);([^;()]*);([^;()]*);[^;()]*;[^;()]*;([^;()]+)[^()]*\)')) {
            $type, $flags, $rights, $who = 1..4 | ForEach-Object { $ace.Groups[$_].Value }
            $change = if ($rights -like '0x*') { [Convert]::ToInt64($rights.Substring(2), 16) -band $mask } else { $rights -cmatch ('^(..)*(' + $names + ')') }
            $counts = if ($Above) { $change -and -not $flags.Contains('IO') } else { -not ($who -in 'CO', 'S-1-3-0' -and $flags.Contains('IO')) }
            if (@('A', 'OA', 'XA', 'ZA') -ccontains $type -and $Allowed -notcontains $who -and $counts) { $who }
        }
    }

    function Invoke-Install {
        # Over the network the trust stays with the key and the Node pins this installer's repository
        # holds, so a pasted line cannot swap either for its own (security review M4).
        if ($Base -notmatch '^file:' -and (Or-Default $env:LFJ_RELEASE_KEY '')) { throw 'LFJ_RELEASE_KEY is taken only with a file: LFJ_RELEASE_BASE.' }
        if ($NodeDist -notmatch '^file:' -and $NodeDist -ne 'https://nodejs.org/dist') { throw 'LFJ_NODE_DIST takes only a file: URL.' }
        if ((Or-Default $env:LFJ_NODE_PINS 'file:') -notmatch '^file:') { throw 'LFJ_NODE_PINS takes only a file: URL.' }
        if (-not $Arch) { throw ('no Node build exists for ' + $Machine + ' Windows.') }
        Say ('Lens for Jira: installing for win-' + $Arch + ' into ' + $Root)
        $work = Join-Path ([IO.Path]::GetTempPath()) ('lens-for-jira-' + [guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $work
        $tls, $staging, $nodeNew = [Net.ServicePointManager]::SecurityProtocol, $null, $null
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Get-File "$Release/manifest.json" (Join-Path $work 'manifest.json')
            Get-File "$Release/manifest.json.sig" (Join-Path $work 'manifest.json.sig')
            if ($DryRun) {
                $named = (Get-Content -Raw (Join-Path $work 'manifest.json') | ConvertFrom-Json).version
                Say ('[plan] release ' + $named + ' from ' + $Release + ', its signature checked with the installed Node')
                Say ('[plan] the Node ' + $Pins + ' pins for win-' + $Arch + ', from ' + $NodeDist + ' into ' + (Join-Path $Root 'runtime\node'))
                Say ('[plan] unpack the release into ' + (Join-Path $Root ('versions\' + $named)) + ' and name it in current.json')
                Say ('[plan] Start menu shortcut ' + (Join-Path $Apps 'Lens for Jira.lnk'))
                Say ('[plan] start at sign-in ' + (Join-Path $Startup 'Lens for Jira.lnk') + ', unless it was turned off in Settings')
                if (-not $Key) { Say '[plan] this installer carries no release key yet, so a real run stops before it installs' }
                return 0
            }
            if (-not $Key) { throw 'this installer carries no release key yet.' }
            if (-not (Test-Path -LiteralPath $Tar)) { Say ('Lens for Jira needs ' + $Tar + ', which Windows 10 1803 and later include.'); return 1 }
            # Node: the version the pins beside this installer name, so the Node that runs the checks below is
            # trusted as this installer is, not as nodejs.org is; it goes into paths, so it is three numbers.
            Get-File $Pins (Join-Path $work 'node-sha256.txt')
            $pin = Select-String -CaseSensitive -LiteralPath (Join-Path $work 'node-sha256.txt') -Pattern ('^([0-9a-f]{64})  (node-v([0-9]+\.[0-9]+\.[0-9]+)-win-' + $Arch + '\.zip)$') | Select-Object -First 1
            if (-not $pin) { throw ($Pins + ' pins no Node for win-' + $Arch + '.') }
            $want, $zip, $pinned = @(1, 2, 3 | ForEach-Object { $pin.Matches[0].Groups[$_].Value })
            Protect-Root
            $null = New-Item -ItemType Directory -Force -Path (Join-Path $Root 'runtime')

            $have = if (Test-Path -LiteralPath $Node) { try { ([string](& $Node --version)).Trim().TrimStart('v') } catch { '' } }
            if ($have -eq $pinned) {
                Say ('Node ' + $pinned + ': already in place')
            } else {
                Say ('Downloading Node ' + $pinned)
                Get-File "$NodeDist/v$pinned/$zip" (Join-Path $work $zip)
                $got = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $work $zip)).Hash.ToLowerInvariant()
                if ($got -cne $want) { throw ($zip + ' is not the archive pinned for it in ' + $Pins + '.') }
                $nodeNew = Join-Path $Root 'runtime\.node-new'
                if (Test-Path -LiteralPath $nodeNew) { Remove-Item -Recurse -Force -LiteralPath $nodeNew }
                $null = New-Item -ItemType Directory -Path $nodeNew
                # tar.exe reads zip too, and far faster than Expand-Archive on Node's thousands of files.
                & $Tar -xf (Join-Path $work $zip) -C $nodeNew
                if ($LASTEXITCODE -ne 0) { throw ($zip + ' could not be unpacked.') }
                # The new Node runs the checks and takes the old one's place only once the release
                # verified, so a release that fails leaves the copy on the Node it runs on (M2).
                $Node = Join-Path (Get-ChildItem -LiteralPath $nodeNew -Directory | Select-Object -First 1).FullName 'node.exe'
            }

            $verify = Join-Path $work 'verify.mjs'
            [IO.File]::WriteAllText($verify, @'
import { createHash, createPublicKey, verify } from "node:crypto";
import { globSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import path from "node:path";
const [command, ...args] = process.argv.slice(2);
const VERSION = /^(0|[1-9]\d{0,8})\.(0|[1-9]\d{0,8})\.(0|[1-9]\d{0,8})$/;
const fail = (why) => { process.stderr.write(`${why}\n`); process.exit(1); };
const order = (a, b) => {
	const x = a.split(".").map(Number), y = b.split(".").map(Number);
	for (let i = 0; i < 3; i += 1) if (x[i] !== y[i]) return x[i] < y[i] ? -1 : 1;
	return 0;
};
const writeCurrent = (root, current) => {
	const file = path.join(root, "current.json");
	writeFileSync(`${file}.tmp`, `${JSON.stringify(current, null, 2)}\n`, { flush: true });
	renameSync(`${file}.tmp`, file);
};
const readCurrent = (root) => {
	try { return JSON.parse(readFileSync(path.join(root, "current.json"), "utf8")); }
	catch (error) { if (!(error instanceof SyntaxError)) return null; }
	// A power cut left it cut: as the launcher does, the newest whole version there is written as the installed one.
	const [version, previous = null] = globSync("*/scripts/start.mjs", { cwd: path.join(root, "versions") })
		.map((script) => script.split(path.sep, 1)[0]).filter((name) => VERSION.test(name)).sort((a, b) => order(b, a));
	if (version === undefined) return null;
	const current = { version, previous, trial: false, failed: [] };
	writeCurrent(root, current);
	return current;
};
if (command === "manifest") {
	const [file, sigFile, key] = args;
	const bytes = readFileSync(file);
	let publicKey;
	try { publicKey = createPublicKey({ key: { kty: "OKP", crv: "Ed25519", x: key }, format: "jwk" }); }
	catch { fail("the release key in this installer is not valid"); }
	const signature = Buffer.from(readFileSync(sigFile, "utf8").trim(), "base64");
	if (!verify(null, bytes, publicKey, signature)) fail("the manifest signature does not verify");
	const manifest = JSON.parse(bytes.toString("utf8"));
	if (manifest.name !== "lens-for-jira" || !VERSION.test(manifest.version) || !VERSION.test(manifest.minNode))
		fail("the manifest does not parse");
	if (order(process.versions.node.replace(/-.*/, ""), manifest.minNode) < 0)
		fail(`this release needs Node ${manifest.minNode}`);
	const archive = (manifest.assets ?? []).find((asset) => asset.name === `lens-for-jira-${manifest.version}.tar.gz`);
	if (!archive || !/^[0-9a-f]{64}$/.test(archive.sha256) || !Number.isInteger(archive.size) || archive.size > 314572800)
		fail("the manifest names no archive");
	console.log([manifest.version, archive.name, archive.sha256, archive.size].join(" "));
} else if (command === "archive") {
	const [file, sha256, size] = args;
	const bytes = readFileSync(file);
	if (bytes.length !== Number(size) || createHash("sha256").update(bytes).digest("hex") !== sha256)
		fail("the archive is not the one the manifest signed");
} else if (command === "installed") {
	const current = readCurrent(args[0]);
	console.log(current && VERSION.test(current.version) ? current.version : "");
} else if (command === "order") {
	console.log(order(args[0], args[1]));
} else if (command === "set-current") {
	const [root, next] = args;
	const before = readCurrent(root);
	const named = before && VERSION.test(before.version) ? before.version : null;
	// The version to go back to is the last one that started; one still on trial has not.
	const started = named !== null && before.trial === true && VERSION.test(before.previous ?? "") ? before.previous : named;
	// A version the person goes back from is never staged again; a newer release still is.
	const left = named !== null && order(next, named) < 0 ? [named] : [];
	const failed = [...new Set([...(before?.failed ?? []), ...left])].filter((one) => one !== next);
	const current = named === null ? { version: next, previous: null, trial: false, failed: [] }
		: named === next ? { ...before, failed }
		: started !== next ? { version: next, previous: started, trial: true, failed }
		: { version: next, previous: null, trial: false, failed };
	writeCurrent(root, current);
	// The folders to keep: the new version, the one to go back to, and the one current.json
	// named before, which may be the one running or starting now.
	console.log([...new Set([next, current.previous, named].filter(Boolean))].join(" "));
} else fail(`unknown check ${command}`);
'@, (New-Object Text.UTF8Encoding $false))
            $line = & $Node $verify manifest (Join-Path $work 'manifest.json') (Join-Path $work 'manifest.json.sig') $Key
            if ($LASTEXITCODE -ne 0 -or -not $line) { throw ('the release at ' + $Release + ' did not verify.') }
            $version, $archive, $sum, $size = ([string]$line).Trim().Split(' ')
            $installed = ([string](& $Node $verify installed $Root)).Trim()
            if ($installed -and ([string](& $Node $verify order $version $installed)).Trim() -eq '-1' -and -not (Test-Flag $env:LFJ_ALLOW_DOWNGRADE)) {
                throw ('version ' + $installed + ' is installed, newer than ' + $version + '. Set LFJ_ALLOW_DOWNGRADE=1 to go back.')
            }
            Say ('Release ' + $version + ': signature verified')

            # A folder counts as unpacked only when it came from the archive this manifest signs, which
            # the updater marks alike: one left by a test release of the same number is unpacked again (M6).
            $target = Join-Path $Root ('versions\' + $version)
            $mark = Join-Path $target '.archive-sha256'
            if ((Test-Path -LiteralPath (Join-Path $target 'scripts\start.mjs')) -and (Test-Path -LiteralPath $mark) -and (Get-Content -Raw -LiteralPath $mark).Trim() -eq $sum) {
                Say ('Version ' + $version + ': already unpacked')
            } else {
                Get-File "$Base/download/v$version/$archive" (Join-Path $work $archive)
                & $Node $verify archive (Join-Path $work $archive) $sum $size
                if ($LASTEXITCODE -ne 0) { throw ($archive + ' is not the archive the manifest signed.') }
                $staging = Join-Path $Root ('versions\.staging-' + $version + '-' + $PID)
                $null = New-Item -ItemType Directory -Force -Path $staging
                & $Tar -xzf (Join-Path $work $archive) -C $staging
                if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath (Join-Path $staging 'scripts\start.mjs'))) { throw ($archive + ' could not be unpacked.') }
                # Only files and folders, as the updater's own reader takes: a link, a junction or a hard
                # link is refused before anything is laid down (security review M5).
                $link = Get-ChildItem -Force -Recurse -LiteralPath $staging | Where-Object { $_.LinkType -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } | Select-Object -First 1
                if ($link) { throw ($archive + ' holds a link.') }
                [IO.File]::WriteAllText((Join-Path $staging '.archive-sha256'), "$sum`n")
                if (Test-Path -LiteralPath $target) { Remove-Item -Recurse -Force -LiteralPath $target }
                Move-Item -LiteralPath $staging -Destination $target
                Say ('Version ' + $version + ': unpacked')
            }
            # The release's place-version.ps1 puts this version in place, run from its text as its header says;
            # its lines go to the host, since this function's output is its code.
            $place = [scriptblock]::Create([IO.File]::ReadAllText((Join-Path $target 'scripts\app\place-version.ps1')))
            & $place $Root $Apps $Node $nodeNew $verify $version (Test-Flag $env:LFJ_NO_AUTO_UPDATE) | Out-Host
            Say ''
            Say ('Lens for Jira ' + $version + ' is installed. Start it from the Start menu: Lens for Jira.')
            Say $(if ($installed) { 'Version ' + $version + ' is in place, and Lens opens as before.' } else { 'The first start opens your browser on the welcome screen: type your Jira site and email, then press Paste token.' })
            $background = Join-Path $Root 'bin\lens-for-jira-background.cmd'
            if (-not (Test-Flag $env:LFJ_NOSTART)) { Start-Process -FilePath $background -ArgumentList '--mode=live' -WorkingDirectory $Root -WindowStyle Hidden }
            return 0
        } finally {
            [Net.ServicePointManager]::SecurityProtocol = $tls
            # What a failed run leaves half made goes; .NET removes a link and never what it names.
            foreach ($left in @($staging, $nodeNew)) { if ($left -and (Test-Path -LiteralPath $left)) { try { [IO.Directory]::Delete($left, $true) } catch { } } }
            Remove-Item -Recurse -Force -LiteralPath $work -ErrorAction SilentlyContinue
        }
    }

    # A failure ends in one line, as in install.sh; the code is the last value out, whatever a tool printed.
    try {
        $code = [int](@(Invoke-Install) | Select-Object -Last 1)
    } catch {
        Say ('Lens for Jira was not installed: ' + $_.Exception.Message)
        $code = 1
    }
    # As a file the exit code is the process's; piped, exit would close the person's window.
    if ($PSCommandPath) { exit $code }
    $global:LASTEXITCODE = $code
}
