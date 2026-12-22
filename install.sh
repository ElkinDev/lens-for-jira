#!/bin/bash
# Lens for Jira for macOS and Linux. Installs the latest release for this user, with its own copy
# of Node, so nothing needs to be installed first and nothing asks for an administrator. Run it
# again to update: settings, data and the token in the keychain are kept.
#
#   curl -fsSL https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/install.sh | bash
#
# Options go after `bash -s --`:
#   --dry-run           say what it would do and change nothing (or LFJ_DRYRUN=1)
#   --no-start          do not open the app at the end (or LFJ_NOSTART=1)
#
# The first install also starts Lens when you sign in, in the background with no browser, so the
# app icon opens it at once: a LaunchAgent on macOS, an autostart entry on Linux. Settings turns
# it off, and a later run keeps it as you left it.
#   --no-auto-update    turn the check for new versions off
#   --version X.Y.Z     install that release instead of the latest; an older one than the
#                       installed version needs LFJ_ALLOW_DOWNGRADE=1, and the version left is
#                       then never offered again by the updater, while a newer release still is
#
# The outside world can be replaced through the environment, which the tests and mirrors use.
# Nothing is read over plain http, and a key or a Node from elsewhere only from a folder on disk:
#   LFJ_RELEASE_BASE  where releases are read, by default https://github.com/ElkinDev/lens-for-jira/releases;
#                     a folder written by `npm run release` works as a file:// URL
#   LFJ_NODE_DIST     where Node is downloaded: https://nodejs.org/dist, or a file:// URL
#   LFJ_NODE_PINS     the Node version and archive sums to take, by default node-sha256.txt beside
#                     this installer on GitHub; a file:// URL only
#   LFJ_INSTALL_ROOT  the install folder (default below)
#   LFJ_APPS_DIR      where the app icon (macOS) or the desktop entry (Linux) goes
#   LFJ_RELEASE_KEY   the public key a manifest must verify against, for a test release on disk
#   LFJ_LSREGISTER    the LaunchServices tool; none skips the registration
# Written for the bash 3.2 macOS ships. Everything runs inside main, which the last line calls,
# so a download cut short under `curl | bash` defines nothing whole and runs nothing.
set -euo pipefail

main() {
PUBLIC_KEY="oxncjKxRSN7xA-rMjsJBJG05c0OHV_aF1vmHht7dVqA"
BASE="${LFJ_RELEASE_BASE:-https://github.com/ElkinDev/lens-for-jira/releases}"
NODE_DIST="${LFJ_NODE_DIST:-https://nodejs.org/dist}"
PINS="${LFJ_NODE_PINS:-https://raw.githubusercontent.com/ElkinDev/lens-for-jira/main/node-sha256.txt}"
KEY="${LFJ_RELEASE_KEY:-$PUBLIC_KEY}"
DRY="${LFJ_DRYRUN:-}"
NOSTART="${LFJ_NOSTART:-}"
AUTO=""
PIN=""

while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY=1 ;;
        --no-start) NOSTART=1 ;;
        --no-auto-update) AUTO=off ;;
        --version) PIN="${2:-}"; shift ;;
        *) echo "unknown option: $1"; exit 1 ;;
    esac
    shift
done

say() { printf '%s\n' "$*"; }
die() { printf 'Lens for Jira was not installed: %s\n' "$*" >&2; exit 1; }
# Over the network the trust stays with the key and the Node pins this installer's repository
# holds, so a pasted line cannot swap either for its own (security review M4 of 2026-12-17).
case "$BASE" in file:*) ;; *) [ -z "${LFJ_RELEASE_KEY:-}" ] || die "LFJ_RELEASE_KEY is taken only with a file: LFJ_RELEASE_BASE" ;; esac
case "$NODE_DIST" in file:* | https://nodejs.org/dist) ;; *) die "LFJ_NODE_DIST takes only a file: URL" ;; esac
case "${LFJ_NODE_PINS:-file:}" in file:*) ;; *) die "LFJ_NODE_PINS takes only a file: URL" ;; esac

case "$(uname -s)" in
    Darwin) OS=darwin ;;
    Linux) OS=linux ;;
    *) die "this installer is for macOS and Linux; on Windows use install.ps1" ;;
esac
case "$(uname -m)" in
    arm64|aarch64) ARCH=arm64 ;;
    x86_64|amd64) ARCH=x64 ;;
    *) die "no Node build exists for $(uname -m)" ;;
esac
# A shell under Rosetta reads x86_64 on an Apple chip, which runs the arm64 build natively.
if [ "$OS" = darwin ] && [ "$ARCH" = x64 ] && [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = 1 ]; then
    ARCH=arm64
fi
if [ "$OS" = darwin ]; then
    ROOT="${LFJ_INSTALL_ROOT:-$HOME/Library/Application Support/lens-for-jira}"
    APPS="${LFJ_APPS_DIR:-$HOME/Applications}"
else
    ROOT="${LFJ_INSTALL_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/lens-for-jira}"
    APPS="${LFJ_APPS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/applications}"
fi
NODE="$ROOT/runtime/node/bin/node"
if [ -n "$PIN" ]; then RELEASE="$BASE/download/v$PIN"; else RELEASE="$BASE/latest/download"; fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/lens-for-jira.XXXXXX")"
trap 'rm -rf "$WORK" "$ROOT/runtime/.node-new"' EXIT
# https only, redirects included; a third argument caps the size in bytes.
fetch() { curl -fsSL --proto '=https,file' --proto-redir '=https' --tlsv1.2 --retry 2 ${3:+--max-filesize "$3"} \
    -o "$2" "$1" || die "could not download $1"; }
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1; }

say "Lens for Jira: installing for $OS-$ARCH into $ROOT"
fetch "$RELEASE/manifest.json" "$WORK/manifest.json"
fetch "$RELEASE/manifest.json.sig" "$WORK/manifest.json.sig"

if [ -n "$DRY" ]; then
    named="$(sed -n 's/^  "version": "\([0-9.]*\)",$/\1/p' "$WORK/manifest.json")"
    say "  (dry) release ${named:-unknown} from $RELEASE, its signature checked with the installed Node"
    say "  (dry) the Node $PINS pins for $OS-$ARCH, from $NODE_DIST into $ROOT/runtime/node, unless it is there"
    say "  (dry) unpack the release into $ROOT/versions/${named:-<version>} and name it in $ROOT/current.json"
    say "  (dry) launcher $ROOT/launcher.mjs and command $ROOT/bin/lens-for-jira"
    if [ "$OS" = darwin ]; then say "  (dry) app $APPS/Lens for Jira.app"; else say "  (dry) desktop entry $APPS/lens-for-jira.desktop"; fi
    if [ "$OS" = darwin ]; then login="$HOME/Library/LaunchAgents/io.github.elkindev.lens-for-jira.plist"; else login="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/lens-for-jira.desktop"; fi
    say "  (dry) start at sign-in $login, unless it was turned off in Settings"
    [ -n "$KEY" ] || say "  (dry) this installer carries no release key yet, so a real run stops before it installs"
    exit 0
fi
[ -n "$KEY" ] || die "this installer carries no release key yet, so no release can be verified"

# Node: the one version the pins name, read from beside this installer, so the Node that runs the
# checks below is trusted as this installer is, not as nodejs.org is (owner decision 3). The line
# names a version of three numbers, which goes into paths, or it is no pin.
fetch "$PINS" "$WORK/node-sha256.txt"
pin="^([0-9a-f]{64})  (node-v([0-9]+\.[0-9]+\.[0-9]+)-$OS-$ARCH\.tar\.gz)\$"
line="$(grep -E -m 1 "$pin" "$WORK/node-sha256.txt")" || die "$PINS pins no Node for $OS-$ARCH"
[[ "$line" =~ $pin ]] && want="${BASH_REMATCH[1]}" file="${BASH_REMATCH[2]}" PINNED="${BASH_REMATCH[3]}"
# On macOS the install folder is also the app's data folder, which the server refuses unless it is the user's alone.
mkdir -p "$ROOT"
chmod 700 "$ROOT"

# The Node in place stays when it is the pinned version; any other, older or newer, is replaced.
HAVE=""
if [ -x "$NODE" ]; then HAVE="$("$NODE" --version 2>/dev/null | sed 's/^v//')" || HAVE=""; fi
if [ "$HAVE" = "$PINNED" ]; then
    say "Node $PINNED: already in place"
else
    say "Downloading Node $PINNED"
    fetch "$NODE_DIST/v$PINNED/$file" "$WORK/$file"
    [ "$(sha256 "$WORK/$file")" = "$want" ] || die "Node $file is not the archive pinned for it in $PINS"
    mkdir -p "$ROOT/runtime"
    rm -rf "$ROOT/runtime/.node-new" "$ROOT/runtime/.node-old"
    mkdir "$ROOT/runtime/.node-new"
    tar -xzf "$WORK/$file" -C "$ROOT/runtime/.node-new" --strip-components 1 || die "could not unpack $file"
    # The new Node runs the checks and takes the old one's place only once the release verified,
    # so a release that fails leaves the copy on the Node it runs on (security review M2).
    NODE="$ROOT/runtime/.node-new/bin/node"
fi

# The checks run in that Node: the signature, the archive, the versions, current.json.
cat > "$WORK/verify.mjs" <<'JS'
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
JS
check() { "$NODE" "$WORK/verify.mjs" "$@"; }

read -r VERSION ARCHIVE SUM SIZE <<EOF
$(check manifest "$WORK/manifest.json" "$WORK/manifest.json.sig" "$KEY" || echo)
EOF
[ -n "${SIZE:-}" ] || die "the release at $RELEASE did not verify"
INSTALLED="$(check installed "$ROOT")"
if [ -n "$INSTALLED" ] && [ "$(check order "$VERSION" "$INSTALLED")" = -1 ] && [ -z "${LFJ_ALLOW_DOWNGRADE:-}" ]; then
    die "version $INSTALLED is installed, newer than $VERSION; set LFJ_ALLOW_DOWNGRADE=1 to go back"
fi
say "Release $VERSION: signature verified"

# A folder counts as unpacked only when it came from the archive this manifest signs, which the
# updater marks alike: one left by a test release of the same number is unpacked again (M6).
if [ -f "$ROOT/versions/$VERSION/scripts/start.mjs" ] && [ "$(cat "$ROOT/versions/$VERSION/.archive-sha256" 2>/dev/null)" = "$SUM" ]; then
    say "Version $VERSION: already unpacked"
else
    fetch "$BASE/download/v$VERSION/$ARCHIVE" "$WORK/$ARCHIVE" 314572800
    check archive "$WORK/$ARCHIVE" "$SUM" "$SIZE" || die "$ARCHIVE is not the archive the manifest signed"
    staging="$ROOT/versions/.staging-$VERSION-$$"
    mkdir -p "$staging"
    tar -xzf "$WORK/$ARCHIVE" -C "$staging" || { rm -rf "$staging"; die "could not unpack $ARCHIVE"; }
    # Only files and folders, as the updater's own reader takes (security review M5).
    [ -z "$(find "$staging" ! -type f ! -type d -print -quit; find "$staging" -type f -links +1 -print -quit)" ] \
        || { rm -rf "$staging"; die "$ARCHIVE holds a link"; }
    [ -f "$staging/scripts/start.mjs" ] || { rm -rf "$staging"; die "$ARCHIVE holds no app"; }
    printf '%s\n' "$SUM" > "$staging/.archive-sha256"
    rm -rf "$ROOT/versions/$VERSION"
    mv "$staging" "$ROOT/versions/$VERSION"
    say "Version $VERSION: unpacked"
fi
if [ "$NODE" != "$ROOT/runtime/node/bin/node" ]; then
    [ ! -d "$ROOT/runtime/node" ] || mv "$ROOT/runtime/node" "$ROOT/runtime/.node-old"
    mv "$ROOT/runtime/.node-new" "$ROOT/runtime/node"
    rm -rf "$ROOT/runtime/.node-old"
    NODE="$ROOT/runtime/node/bin/node"
fi
KEEP=" $(check set-current "$ROOT" "$VERSION") "
for dir in "$ROOT"/versions/* "$ROOT"/versions/.staging-*; do
    [ -e "$dir" ] || continue
    case "$KEEP" in *" $(basename "$dir") "*) ;; *) rm -rf "$dir" ;; esac
done

# A version on trial has not started yet: the launcher in place takes its file once it did, so a
# broken release cannot break the way back (security review M7).
if [ ! -f "$ROOT/launcher.mjs" ] || ! grep -q '"trial": true' "$ROOT/current.json"; then
    cp "$ROOT/versions/$VERSION/scripts/app/launcher.mjs" "$ROOT/launcher.mjs.new"
    mv "$ROOT/launcher.mjs.new" "$ROOT/launcher.mjs"
fi
mkdir -p "$ROOT/bin"
cat > "$ROOT/bin/lens-for-jira" <<'SH'
#!/bin/sh
# Starts Lens for Jira on the version current.json names; passes its options on (--mode=demo, --stop, --connect).
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
exec "$ROOT/runtime/node/bin/node" "$ROOT/launcher.mjs" "$@"
SH
chmod 755 "$ROOT/bin/lens-for-jira"
if [ "$AUTO" = off ]; then
    printf '{"auto":false}\n' > "$ROOT/update.json"
elif [ ! -f "$ROOT/update.json" ]; then
    printf '{"auto":true}\n' > "$ROOT/update.json"
fi
# Start at sign-in: on the first install, and kept as Settings left it after that, its paths
# written again. The release's own script writes the entry, as the page's switch does.
LOGIN="$ROOT/versions/$VERSION/scripts/app/start-at-login.mjs"
if [ -f "$LOGIN" ]; then
    "$NODE" "$LOGIN" install --root="$ROOT" || say "Start at sign-in was not set up; Settings can turn it on."
fi

# The app icon (macOS) or the desktop entry (Linux): the release's own script writes it.
bash "$ROOT/versions/$VERSION/scripts/app/app-entry.sh" "$ROOT" "$APPS" "$VERSION" \
    || say "The app entry was not written; start Lens with $ROOT/bin/lens-for-jira."
say ""
# Only a first install promises the welcome screen: a copy already in place may be connected.
if [ "$OS" = darwin ]; then
    APP="$APPS/Lens for Jira.app"
    say "Lens for Jira $VERSION is installed: $APP"
    if [ -z "$INSTALLED" ]; then
        say "Open it from Spotlight or Launchpad. The first start opens your browser on the welcome screen:"
        say "type your Jira site and email, then press Paste token."
    else say "Open it from Spotlight or Launchpad. Version $VERSION is in place, and Lens opens as before."; fi
    if [ -z "$NOSTART" ]; then open "$APP"; fi
else
    say "Lens for Jira $VERSION is installed. Start it from your applications menu, or run:"
    say "  \"$ROOT/bin/lens-for-jira\""
    if [ -z "$INSTALLED" ]; then
        say "The first start opens your browser on the welcome screen: type your Jira site and email, then"
        say "press Paste token. Without zenity, run it with --connect in a terminal for the token instead."
    else say "Version $VERSION is in place, and Lens opens as before."; fi
fi
}

main "$@"
