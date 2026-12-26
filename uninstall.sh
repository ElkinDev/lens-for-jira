#!/bin/bash
# Removes Lens for Jira from this Mac or Linux machine: stops it, then removes its versions, its
# own Node, the launcher and its log, the app icon or desktop entry, on a Mac the app that finds the
# page that is open, and the start at sign-in (the LaunchAgent, unloaded first, or the autostart
# entry). Settings, cache, logs and the token in the keychain are kept unless --purge is given,
# which removes them too.
#
#   curl -fsSL https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/uninstall.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/uninstall.sh | bash -s -- --purge
#
# --dry-run says what it would remove and removes nothing. LFJ_INSTALL_ROOT and LFJ_APPS_DIR name
# the folders as install.sh reads them; LFJ_LAUNCHCTL names launchctl, and none leaves launchd alone;
# LFJ_KEYCHAIN names the keychain file --purge clears instead of the default ones.
set -uo pipefail

PURGE=""
DRY="${LFJ_DRYRUN:-}"
while [ $# -gt 0 ]; do
    case "$1" in
        --purge) PURGE=1 ;;
        --dry-run) DRY=1 ;;
        *) echo "unknown option: $1"; exit 1 ;;
    esac
    shift
done

say() { printf '%s\n' "$*"; }
remove() {
    [ -e "$1" ] || [ -L "$1" ] || return 0
    if [ -n "$DRY" ]; then say "  (dry) remove $1"; else rm -rf "$1" && say "Removed $1"; fi
}

case "$(uname -s)" in
    Darwin)
        ROOT="${LFJ_INSTALL_ROOT:-$HOME/Library/Application Support/lens-for-jira}"
        ENTRY="${LFJ_APPS_DIR:-$HOME/Applications}/Lens for Jira.app"
        DATA="$HOME/Library/Application Support/lens-for-jira"
        CACHE="$HOME/Library/Caches/lens-for-jira"
        LOGS="$HOME/Library/Logs/lens-for-jira"
        LOGIN="$HOME/Library/LaunchAgents/io.github.elkindev.lens-for-jira.plist"
        ;;
    Linux)
        ROOT="${LFJ_INSTALL_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/lens-for-jira}"
        ENTRY="${LFJ_APPS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/applications}/lens-for-jira.desktop"
        DATA="${XDG_CONFIG_HOME:-$HOME/.config}/lens-for-jira"
        CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/lens-for-jira"
        LOGS="${XDG_STATE_HOME:-$HOME/.local/state}/lens-for-jira"
        LOGIN="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/lens-for-jira.desktop"
        ;;
    *) say "This uninstaller is for macOS and Linux; on Windows use uninstall.ps1."; exit 1 ;;
esac

if [ -x "$ROOT/bin/lens-for-jira" ] && [ -z "$DRY" ]; then
    "$ROOT/bin/lens-for-jira" --stop >/dev/null 2>&1 && say "Any running copy was stopped."
fi
# The LaunchAgent is unloaded once the copy has stopped, so launchd does not start it again.
LAUNCHCTL="${LFJ_LAUNCHCTL:-/bin/launchctl}"
if [ -f "$LOGIN" ] && [ "$(uname -s)" = Darwin ] && [ -z "$DRY" ] && [ "$LAUNCHCTL" != none ]; then
    "$LAUNCHCTL" bootout "gui/$(id -u)/io.github.elkindev.lens-for-jira" >/dev/null 2>&1 || true
fi
remove "$LOGIN"
for item in versions runtime bin launcher.mjs launcher.log current.json update.json update-check.json start-at-login.json open-at-login.json; do
    remove "$ROOT/$item"
done
remove "$ENTRY"
# The app that brings the open page to the front on a Mac, in the folder of the data as
# status-icon-mac-page.sh reads it, and what a look that was killed left beside it. LFJ_HOME may name
# a folder where the person keeps a page-app of their own, so anything else in it stays.
PAGE_APP="${LFJ_HOME:-$DATA}/page-app"
for item in "$PAGE_APP/Lens for Jira.app" "$PAGE_APP"/lens-look.??????; do
    remove "$item"
done
[ -n "$DRY" ] || rmdir "$PAGE_APP" 2>/dev/null || true
if [ -z "$PURGE" ]; then
    [ -n "$DRY" ] || rmdir "$ROOT" 2>/dev/null || true
    say ""
    say "Lens for Jira was removed. Settings, cache, logs and the stored token are kept; run with --purge to remove them too."
    exit 0
fi

# The keychain holds the token, every entry of service lens-for-jira, one per site and email, and
# the key that seals the data, service lens-for-jira.data-key; without that key the data left
# behind could never be opened again, so it goes too. LFJ_KEYCHAIN names the keychain file the
# app was told to use instead of the default ones, as a test or a proof does, and every call
# names it then. On Linux the token lives only in memory.
if [ "$(uname -s)" = Darwin ]; then
    KEYCHAIN=()
    [ -z "${LFJ_KEYCHAIN:-}" ] || KEYCHAIN=("$LFJ_KEYCHAIN")
    for service in lens-for-jira lens-for-jira.data-key; do
        if [ -n "$DRY" ]; then
            say "  (dry) remove every keychain entry of service $service"
            continue
        fi
        count=0
        while [ "$count" -lt 100 ] && security delete-generic-password -s "$service" ${KEYCHAIN[@]+"${KEYCHAIN[@]}"} >/dev/null 2>&1; do
            count=$((count + 1))
        done
        [ "$service" = lens-for-jira ] && what="stored token(s)" || what="data key(s)"
        say "Removed $count $what from the keychain."
    done
fi
for dir in "$DATA" "$CACHE" "$LOGS" "$ROOT"; do
    case "$dir" in "" | "/" | "$HOME" | "$HOME/") say "Skipped $dir, which is not the app's own folder."; continue ;; esac
    remove "$dir"
done
if [ -n "${LFJ_HOME:-}" ]; then
    say "LFJ_HOME names $LFJ_HOME as the data folder; remove it by hand if it holds only Lens for Jira data."
fi
say ""
say "Lens for Jira and its data were removed."
