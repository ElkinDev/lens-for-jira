# Lens for Jira

Lens for Jira is a local app that reads your Jira Cloud boards and shows them in your browser: your day, the board, the backlog, the stand-up and the releases. It runs on your own computer, talks to your Jira site, and keeps your API token in the system's protected store. It also asks your company's public website for its logo, to show it beside the board's name: it sends only the website's address, nothing about you or your Jira, and stops asking when you choose another logo in Settings. Lens asks again after about a day when it found no logo, and about once a month when it did. "Create a poker room", in the backlog, opens a planning poker page in your browser with the key and the title of the stories you choose, only when you press it. Settings changes or removes that page, and on Linux you set it there first.

This repository holds the installers and the releases. Installing needs no administrator rights and nothing installed first: the installer brings its own copy of Node.

## See it

![Lens for Jira in use: Home, the active sprint, an issue opened and closed, the sprint by person, the dashboard, a release and the timeline](media/walkthrough-animated.png)

[Watch the same tour as an MP4 video](media/walkthrough.mp4) (43 seconds, no sound).

The video and the pictures come from the built-in demo (`--mode=demo`): the team, the issues, the sprints and the dates are made up, and no real Jira was involved.

| | |
|---|---|
| [![Home](media/home.png)](media/home.png)<br>**Home**: what needs you today, the team's load and what changed lately. | [![The board with an issue open](media/board-issue-sheet.png)](media/board-issue-sheet.png)<br>**Board**: an issue open in its sheet, over the sprint's columns. It opens on its comments, newest first, and a button turns the order. |
| [![Active sprint, the board](media/active-sprint-board.png)](media/active-sprint-board.png)<br>**Active sprint**: Person and Epic draw panels that fold, one per person or epic. | [![Dashboard](media/dashboard.png)](media/dashboard.png)<br>**Dashboard**: the last days, the sprint at a glance, burndown and workload. |
| [![A release](media/release.png)](media/release.png)<br>**Release**: one version's issues, progress and burn-up. | [![Timeline](media/timeline-story-map.png)](media/timeline-story-map.png)<br>**Timeline**: the story map, where each sprint's stories came from. |
| [![Stand-up](media/stand-up.png)](media/stand-up.png)<br>**Stand-up**: how the sprint stands, what is worth raising, then one turn per person. | [![Welcome screen](media/welcome.png)](media/welcome.png)<br>**Welcome**: the first step of connecting to your Jira. |
| [![The board in the dark theme](media/board-dark.png)](media/board-dark.png)<br>**Dark theme**: the same board in the dark theme, which follows your system or the one you pick. | |

## Install

macOS and Linux, in Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/install.sh | bash
```

Windows, in PowerShell:

```powershell
irm https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/install.ps1 | iex
```

The line is written for Windows PowerShell, which comes with Windows, and runs in PowerShell 7 too. If Windows PowerShell answers that it could not create an SSL/TLS secure channel, turn TLS 1.2 on for that window and run the line again:

```powershell
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
```

If Windows Defender stops the line above (it sometimes flags any script piped into PowerShell), save the installer and run it as a file instead:

```powershell
irm https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/install.ps1 -OutFile $HOME\lens-install.ps1; powershell -NoProfile -ExecutionPolicy Bypass -File $HOME\lens-install.ps1
```

When it finishes you have:

| System | App | Program folder | Settings, cache and logs |
|---|---|---|---|
| macOS 13.5 or later | Lens for Jira in `~/Applications`, found by Spotlight and Launchpad | `~/Library/Application Support/lens-for-jira` | `~/Library/Application Support/lens-for-jira`, `~/Library/Caches/lens-for-jira` and `~/Library/Logs/lens-for-jira` |
| Windows 10 (1803) or later, x64 or arm64 | Lens for Jira in the Start menu | `%LOCALAPPDATA%\lens-for-jira` | `%LOCALAPPDATA%\lens-for-jira` |
| Linux (x64 or arm64, glibc 2.28 or later) | Lens for Jira in your applications menu, and `~/.local/share/lens-for-jira/bin/lens-for-jira` | `~/.local/share/lens-for-jira` | `~/.config/lens-for-jira`, `~/.cache/lens-for-jira` and `~/.local/state/lens-for-jira` |

## First start: your Jira API token

Lens for Jira signs in to Jira with your email and an API token. Make the token first:

1. Open https://id.atlassian.com/manage-profile/security/api-tokens and sign in with your Atlassian account.
2. Choose **Create API token** (the classic token, not the one with scopes).
3. Give it a name you will recognise, such as `Lens for Jira`, pick an expiry date, and choose **Create**.
4. Copy the token. Atlassian shows it only once.

On macOS and Windows the installer starts Lens for Jira when it finishes (unless you asked it not to), which opens your browser on the welcome screen; on Linux, open it from your applications menu. Nothing is asked in a terminal:

1. Type your site, the address of your Jira, such as `<your-site>.atlassian.net`. A link copied from any Jira page works too. A site outside atlassian.net asks you to tick **This is my company's Jira** before the token is ever sent there.
2. Type the email you sign in to Jira with.
3. Press **Paste token**. A window of your system opens: paste the token there and confirm.
4. Pick the board you work on. When the link you typed in step 1 was a board's, that board is already picked.
5. Keep the logo Lens for Jira found on your company's public website, or choose another one: another website's icon, an image of yours or the project's icon in Jira.

The token goes from that window straight to the system's protected store, the login keychain on macOS and a file only your Windows account can decrypt on Windows, and never passes through the web page. Lens for Jira checks it against Jira before it moves on to the board. You can change the board later under **Settings**, **Board**.

On Linux the window is zenity's. Without zenity, the token is asked in a terminal instead: run `~/.local/share/lens-for-jira/bin/lens-for-jira --connect`. Linux keeps the token for the current run only.

When the token expires, or to change the account, choose **Disconnect from Jira** under **Settings**, **Disconnect**, and confirm with **Disconnect and remove**. Lens for Jira forgets the connection and what it keeps of your Jira on this computer, changes nothing in Jira, and leads back to the welcome screen. The connect command still asks in a terminal if you prefer it:

```sh
~/Library/Application\ Support/lens-for-jira/bin/lens-for-jira --connect        # macOS
~/.local/share/lens-for-jira/bin/lens-for-jira --connect                         # Linux
& "$env:LOCALAPPDATA\lens-for-jira\bin\lens-for-jira.cmd" --connect              # Windows
```

The app keeps running in the background after the browser opens, with no terminal or console window; on macOS and Windows its lines go to `launcher.log` in the program folder. While it runs, its icon is in the menu bar on macOS and in the notification area on Windows, with **Open Lens** and **Quit Lens**; `LFJ_STATUS_ICON=none` in its environment leaves the icon out. You can also stop it by running the same command with `--stop`.

To try it without a Jira account, add `--mode=demo`: it starts on made-up data.

## Start when you sign in

The install also sets Lens for Jira to start when you sign in to your computer. It starts in the background and opens no browser, so when you open the app it is already running and the page opens at once. Turn it off or on under **Settings**, **This computer**, with **Start Lens when I sign in**; running the install line again keeps your choice. To have the page open in your browser at sign-in as well, turn on **Open Lens in the browser too** under it, which is off at first. On macOS the page opens at most once in twelve hours unless the Mac was restarted, and turning this on counts as one opening, so signing out and in again soon after opens none. Nothing here needs administrator rights.

Both switches are also on Home, with the desktop notifications, in a card named **Set up Lens**: press **Turn on** there. The card shows while something in it can still be turned on. Once all of it is on, or after you press **Hide**, it does not come back by itself; **Set up Lens** in the account menu opens it at any time.

What starts Lens on each system:

| System | What starts it | Where to see it |
|---|---|---|
| macOS | a LaunchAgent, `~/Library/LaunchAgents/io.github.elkindev.lens-for-jira.plist` | System Settings, General, Login Items, under Allow in the Background |
| Windows | a shortcut in your Startup folder, `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\Lens for Jira.lnk` | Task Manager, Startup apps |
| Linux | an autostart entry, `~/.config/autostart/lens-for-jira.desktop` | your desktop's startup applications |

On macOS, a copy started this way that stops with an error is started again after 30 seconds; one stopped with `--stop` stays stopped until the next sign-in. Turning it off in Task Manager shows as off in Settings, and turning it on in Settings turns it on again. On macOS use the switch in Settings rather than the one in Login Items, which Settings cannot read.

## Notifications

Lens for Jira can show a notification on your desktop when someone mentions you in a comment or in a new issue, assigns an issue to you, or comments on an issue you are assigned, reported or watch. It can also tell you when one of those issues changes status, which is off at first. What you do yourself is never told.

They are off until you turn them on: press **Turn on** beside **Desktop notifications** in **Set up Lens** on Home, or go to **Settings**, **Notifications**, and turn on **Desktop notifications**. Your browser asks whether to allow them, so choose to allow. The same place has a switch for each kind and **Send a test**.

Lens looks once a minute while a tab of it is open, even behind other windows. With no tab open it tells you nothing. To have a tab open after you restart, turn on **Open Lens in the browser too**, in **Set up Lens** on Home or under **Settings**, **This computer**.

A notification names the person, the issue's key and its title, or the new status when an issue moves. Press it to open the issue. When more than three issues have news at once, one notification tells you about all of them. The words of a comment stay out unless you turn on **Show the comment's words**. Your system keeps the notifications it shows in a list of its own, outside what Lens encrypts, and may show them on a locked screen.

If none appears, press **Send a test** and check three places:

- The browser's permission for the address Lens opens at. In Chrome and Edge it is under the icon at the left of the address. While it is blocked, the switch in Settings cannot be turned on and says so.
- The browser's own entry in your system's settings: **System Settings**, **Notifications** on macOS, or **Settings**, **System**, **Notifications** on Windows. Allow notifications for the browser there, and check that Focus or Do not disturb is not holding them back.
- The browser's performance settings. A browser that puts unused tabs to sleep can stop the notifications. In Chrome and Edge, add the address Lens opens at under **Always keep these sites active**.

## Updates

Lens for Jira checks this repository's latest release when it starts and every six hours after that. A newer version is downloaded and checked in the background; the bar then shows **X ready** with **Restart**, and while it does the search field and the sync status show only their icons, so the rest of the bar keeps its room. Restarting opens the new version in a new tab; otherwise it starts the next time Lens for Jira starts. If a new version fails to start, Lens for Jira goes back to the one before by itself and does not offer that version again.

The check sends nothing about you or your Jira: one request to GitHub's releases API, with no account, and when a newer release is there, the download of its manifest and archive from this repository. Turn it off under **Settings**, **This computer**, with **Update automatically**, or install with `--no-auto-update` (macOS and Linux) or `$env:LFJ_NO_AUTO_UPDATE = "1"` (Windows). Running the install line again always updates to the latest release, and keeps your settings, data and token.

To go back to an older release, install it by version with the downgrade allowed: `curl -fsSL .../install.sh | LFJ_ALLOW_DOWNGRADE=1 bash -s -- --version X.Y.Z` on macOS and Linux, or `$env:LFJ_VERSION = "X.Y.Z"; $env:LFJ_ALLOW_DOWNGRADE = "1"` before the line on Windows. The version you left is then never offered again, so the app stays on the older one, while a release newer than the one you left is still offered. Running the install line again without `--version` brings back the latest release, the one you left included. After going back to 0.1.13, comments that were not sent yet do not show there; they stay on this computer and show again when Lens is updated.

## How a release is checked

Every release carries `manifest.json`, which names the version and the size and SHA-256 of the app archive, and `manifest.json.sig`, an Ed25519 signature of the manifest. The installers and the app carry the public key and refuse a manifest whose signature does not verify, an archive that does not match it, and an older version than the one installed. Node is downloaded from nodejs.org, in the one version `node-sha256.txt` beside the installers names, and an archive whose SHA-256 is not the one that file holds for it is refused before it runs. An install keeps its Node until the install line runs again, which brings the version named then; a newer release that needs a newer Node than the running one is refused by the updater, and Settings says so, until the install line is run again.

## Node.js

You do not need Node to use Lens for Jira. The installer downloads Node 26.15.1 from nodejs.org, the version `node-sha256.txt` pins, checks the archive's SHA-256 against that list before anything in it runs, and unpacks it into the app's own folder:

| System | The app's Node |
|---|---|
| Windows | `%LOCALAPPDATA%\lens-for-jira\runtime\node` |
| macOS | `~/Library/Application Support/lens-for-jira/runtime/node` |
| Linux | `~/.local/share/lens-for-jira/runtime/node` (under `$XDG_DATA_HOME` when that is set) |

It needs no administrator rights and does not change your PATH, and the app always starts that copy by its full path. A Node already on your computer, 22, 24 or any other, is left alone, and the two live side by side.

The app needs Node 26 or later, the line it is built and tested on; its local store uses Node's built-in `node:sqlite`. The launcher refuses an older Node and says what to install.

If you run Lens for Jira from its source in a terminal and do not want to install Node 26, you can borrow the app's Node for one window. Put its folder first on that window's PATH:

```powershell
$env:Path = "$env:LOCALAPPDATA\lens-for-jira\runtime\node;" + $env:Path                    # Windows PowerShell
```

```sh
export PATH="$HOME/Library/Application Support/lens-for-jira/runtime/node/bin:$PATH"       # macOS, bash or zsh
export PATH="${XDG_DATA_HOME:-$HOME/.local/share}/lens-for-jira/runtime/node/bin:$PATH"    # Linux, bash or zsh
```

`node --version` then names the app's Node, and `npm` comes from the same folder: the Windows zip keeps `npm.cmd` beside `node.exe`, and the macOS and Linux archives keep `npm` in `bin`. The change lasts only for that window; close it and your own Node is back. Do not run `npm install -g` while it is set: npm would write the global packages inside the app's folder, and an install that brings another Node version, or the uninstaller, removes that folder and them with it. If you installed with `LFJ_INSTALL_ROOT`, use the same `runtime/node` path under that folder instead.

The other way is Node 26's portable archive from https://nodejs.org (the `.zip` on Windows, the `.tar.gz` on macOS and Linux), unpacked in a folder of your own and put first on the PATH of the window in the same way (its `bin` folder on macOS and Linux).

## Options

macOS and Linux take options after `bash -s --`, for example `curl -fsSL .../install.sh | bash -s -- --version 0.3.0`. Windows reads them from environment variables set before the line; they stay set for that PowerShell window, so open a new window, or remove one with `Remove-Item Env:LFJ_VERSION`, before a run that should go without them.

| macOS and Linux | Windows | What it does |
|---|---|---|
| `--dry-run` | `$env:LFJ_DRYRUN = "1"` | says what it would do and changes nothing |
| `--no-start` | `$env:LFJ_NOSTART = "1"` | does not start the app at the end |
| `--no-auto-update` | `$env:LFJ_NO_AUTO_UPDATE = "1"` | turns the check for new versions off |
| `--version X.Y.Z` | `$env:LFJ_VERSION = "X.Y.Z"` | installs that release instead of the latest |
| `LFJ_ALLOW_DOWNGRADE=1` | `$env:LFJ_ALLOW_DOWNGRADE = "1"` | lets `--version` install an older release than the one installed |
| `LFJ_INSTALL_ROOT=<folder>` | `$env:LFJ_INSTALL_ROOT = "<folder>"` | installs the program into another folder; settings, cache and logs stay where the table above says, and the uninstaller needs the same value |

## Uninstall

macOS and Linux:

```sh
curl -fsSL https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/uninstall.sh | bash
```

Windows:

```powershell
irm https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/uninstall.ps1 | iex
```

This removes the app, its versions, its copy of Node and the start when you sign in, and keeps your settings, cache, logs and stored token, so installing again picks up where you were. To remove those too, add `--purge` (`curl ... | bash -s -- --purge`) on macOS and Linux, or set `$env:LFJ_PURGE = "1"` before the line on Windows. On macOS the purge also removes every token Lens for Jira stored in the login keychain; on Windows it removes `%LOCALAPPDATA%\lens-for-jira`, which holds the settings, cache, logs and protected token, and the program folder if you moved it. If you installed with `LFJ_INSTALL_ROOT`, set the same value before the uninstall line.

If the uninstaller on Windows says some files are still in use, close Lens for Jira, or sign out and in, and run it again.

## License

Apache License 2.0.
