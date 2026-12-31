#!/bin/sh
# personal-build/build-and-install.sh — build Aeri (ytm-rs), sign it with a
# stable local identity, and install it to /Applications.
#
# why a stable identity: macos/bundle.sh signs the bundle ad hoc (`codesign -s -`).
# An ad-hoc signature changes on every rebuild, and macOS ties per-app identity
# (keychain items, WKWebView sessions) to it, so every local rebuild looks like
# a brand-new app and loses its saved state. Signing with a fixed self-signed
# certificate named `ytm-rs-dev` keeps the same code-signing identity across
# rebuilds.
#
# what it touches: target/, /Applications/ytm-rs.app, and the login keychain
# (one self-signed cert + its key, created once and reused). No tracked file in
# the repo is edited.
#
# usage: sh personal-build/build-and-install.sh
#
# the new bundle is staged and verified in /Applications BEFORE the running
# player is quit, so downtime is the instant swap only.
# DRY_RUN=1 sh personal-build/build-and-install.sh builds, signs, verifies and
# stages but exits before quitting anything.
set -eu

IDENTITY=ytm-rs-dev
VERSION=0.5.1.1
BUNDLE_ID=io.github.grapedjuice.ytm-rs
APP_NAME=ytm-rs.app
BUILT="target/release/$APP_NAME"
INSTALLED="/Applications/$APP_NAME"
# hidden staging path: the new bundle is copied (and verified) here while the
# old app still runs, then swapped in with an instant mv after quit.
STAGED="/Applications/.ytm-rs.incoming"
INSTALLED_OLD="$INSTALLED.old"
# Signal traps must exit explicitly: in sh a trapped INT/TERM runs its action
# and the script would otherwise RESUME executing. The EXIT trap does the
# cleanup work (it also fires when a signal trap exits) and finishes or rolls
# back an interrupted swap — the two atomic renames below are its cases.
cleanup() {
    if [ -e "$INSTALLED" ]; then
        # nothing swapped yet, or the swap already finished: drop leftovers
        rm -rf "$STAGED" "$INSTALLED_OLD"
    elif [ "${STAGED_OK:-0}" = 1 ] && [ -d "$STAGED" ]; then
        # interrupted between the two renames: finish the swap
        mv "$STAGED" "$INSTALLED" && rm -rf "$INSTALLED_OLD"
    elif [ -d "$INSTALLED_OLD" ]; then
        # old bundle renamed aside but staged copy unusable: roll back
        mv "$INSTALLED_OLD" "$INSTALLED" && rm -rf "$STAGED"
    else
        rm -rf "$STAGED"
    fi
    if [ "${ACQUIRED_LOCK:-0}" = 1 ]; then
        rmdir "$STAGED.lock" 2>/dev/null || true
    fi
}
trap 'exit 130' HUP INT TERM
trap 'cleanup' EXIT
LOGIN_KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

# hard limits so a stuck password dialog or unresponsive app fails the run
# instead of hanging forever. cargo gets longer: a cold compile is minutes.
SECURITY_TIMEOUT=120
BUILD_TIMEOUT=1800

# cd to the repo root: this script lives in <repo>/personal-build/.
script_dir=$(cd "$(dirname "$0")" && pwd)
cd "$script_dir/.."

# Run "$@" with a time limit in seconds. macOS ships no timeout(1) by default;
# use coreutils' if present (Homebrew) and fall back to a watchdog subshell.
run_limited() {
    limit=$1
    shift
    if command -v timeout >/dev/null 2>&1; then
        timeout -k 5 "$limit" "$@"
        return
    fi
    "$@" &
    cmd_pid=$!
    (
        sleep "$limit"
        kill -TERM "$cmd_pid" 2>/dev/null || exit 0
        sleep 2
        kill -KILL "$cmd_pid" 2>/dev/null || true
    ) >/dev/null 2>&1 &
    # >/dev/null 2>&1: the watchdog must not inherit the caller's stdio, or a
    # run_limited inside $( ) stalls until its sleep expires (orphaned pipe)
    watch_pid=$!
    set +e
    wait "$cmd_pid"
    status=$?
    set -e
    pkill -P "$watch_pid" 2>/dev/null || true   # kill the watchdog's sleep too
    kill "$watch_pid" 2>/dev/null || true
    wait "$watch_pid" 2>/dev/null || true
    return "$status"
}

# Find an openssl whose `req` understands -addext (needed for the codeSigning
# extended key usage). OpenSSL 1.1.1+ and LibreSSL 3.3+ both do; older builds
# silently ignore the flag, so probe instead of assuming.
find_openssl() {
    for candidate in "$(command -v openssl 2>/dev/null || true)" /usr/bin/openssl; do
        [ -n "$candidate" ] && [ -x "$candidate" ] || continue
        if "$candidate" req -help 2>&1 | grep -q addext; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}

have_identity() {
    security find-identity -v -p codesigning 2>/dev/null | grep -q "$IDENTITY"
}

ensure_identity() {
    if have_identity; then
        echo "identity: reusing existing '$IDENTITY'"
        return 0
    fi

    echo "identity: '$IDENTITY' not found; creating a self-signed codesigning cert"
    openssl_bin=$(find_openssl) || {
        echo "ERROR: no openssl with -addext support found (need OpenSSL 1.1.1+ or LibreSSL 3.3+)." >&2
        exit 1
    }

    # key, cert, p12 and the random p12 passphrase all live in this 0700 temp
    # dir and are deleted once the identity is in the keychain.
    work=$(mktemp -d)
    trap 'exit 130' HUP INT TERM
    trap 'rm -rf "$work"' EXIT

    (
        umask 077
        "$openssl_bin" rand -hex 24 > "$work/pass"
        "$openssl_bin" req -x509 -newkey rsa:3072 -nodes \
            -keyout "$work/key.pem" -out "$work/cert.pem" -days 3650 \
            -subj "/CN=$IDENTITY/O=Caffae" \
            -addext "extendedKeyUsage=codeSigning" \
            -addext "keyUsage=digitalSignature" >/dev/null 2>&1
        # macOS rejects the PBES2/HMAC-SHA256 p12 that OpenSSL 3/4 emit by
        # default ("MAC verification failed during PKCS12 import"), so ask for
        # the 3DES/SHA-1 flavour both OpenSSL and LibreSSL still produce.
        "$openssl_bin" pkcs12 -export -out "$work/identity.p12" \
            -inkey "$work/key.pem" -in "$work/cert.pem" \
            -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1 \
            -passout "file:$work/pass" >/dev/null 2>&1
    )

    # make sure the EKU really landed: codesign silently refuses a cert that
    # lacks the codeSigning usage, and we'd only find out at signing time.
    if ! "$openssl_bin" x509 -in "$work/cert.pem" -noout -text 2>/dev/null | grep -q "Code Signing"; then
        echo "ERROR: generated certificate lacks the codeSigning extended key usage" >&2
        exit 1
    fi

    # import into the login keychain. -T /usr/bin/codesign puts codesign on the
    # key's trusted-app list so signing doesn't prompt for a keychain password
    # on every build.
    p12_pass=$(cat "$work/pass")
    if ! run_limited "$SECURITY_TIMEOUT" security import "$work/identity.p12" \
        -k "$LOGIN_KEYCHAIN" -P "$p12_pass" -T /usr/bin/codesign; then
        echo "ERROR: 'security import' failed (login keychain locked or password prompt refused)." >&2
        echo "Unlock the login keychain in Keychain Access and re-run this script." >&2
        exit 1
    fi

    # mark the cert trusted for code signing. macOS asks for authorization
    # here: a password dialog is EXPECTED and the user is at the machine.
    # Two attempts, then stop — nothing is built or installed yet, so a refusal
    # leaves the machine as it was.
    trusted=0
    for attempt in 1 2; do
        if run_limited "$SECURITY_TIMEOUT" security add-trusted-cert -p codeSign "$work/cert.pem"; then
            trusted=1
            break
        fi
        echo "trust: 'security add-trusted-cert' failed (attempt $attempt of 2)" >&2
    done
    if [ "$trusted" -ne 1 ]; then
        cat >&2 <<EOF
ERROR: could not mark '$IDENTITY' trusted for code signing. Nothing was built or installed.
The certificate and key are already in the login keychain, so finish trust manually
(approve the password dialog when macOS shows it), then re-run this script:
  security find-certificate -c $IDENTITY -p > /tmp/$IDENTITY.pem
  security add-trusted-cert -p codeSign /tmp/$IDENTITY.pem
  rm /tmp/$IDENTITY.pem
EOF
        exit 1
    fi

    rm -rf "$work"
    # re-register the main traps: the $work traps above replaced them (see the
    # note at the STAGED definition for why the signal traps must exit).
    trap 'exit 130' HUP INT TERM
    trap 'cleanup' EXIT
    echo "identity: created '$IDENTITY' and trusted it for codeSign"
}

ensure_identity

# build the release binary and assemble target/release/ytm-rs.app (bundle.sh
# signs it ad hoc; we replace that signature with the stable identity below).
echo "build: cargo build --release --locked"
run_limited "$BUILD_TIMEOUT" cargo build --release --locked
echo "bundle: macos/bundle.sh target/release/ytm-rs $VERSION target/release"
run_limited "$BUILD_TIMEOUT" sh macos/bundle.sh target/release/ytm-rs "$VERSION" target/release

# sign with the stable identity; on failure print codesign's output verbatim
# and stop before touching /Applications, so no unsigned/stale app is installed.
echo "sign: codesign --force --timestamp=none --sign $IDENTITY $BUILT"
if ! sign_out=$(run_limited "$SECURITY_TIMEOUT" codesign --force --timestamp=none --sign "$IDENTITY" "$BUILT" 2>&1); then
    echo "ERROR: codesign failed; not installing. codesign said:" >&2
    printf '%s\n' "$sign_out" >&2
    exit 1
fi

# verify twice: `-dv --verify` checks the signature is valid on disk, and a
# detailed `-dv` shows which Authority signed it. `--verbose=4` is needed
# because at default verbosity codesign only prints Authority for Apple-issued
# certs, not for a self-signed one.
if ! verify_out=$(run_limited 60 codesign -dv --verify "$BUILT" 2>&1); then
    echo "ERROR: signed bundle failed verification; not installing. codesign said:" >&2
    printf '%s\n' "$verify_out" >&2
    exit 1
fi
detail_out=$(run_limited 60 codesign -dv --verbose=4 "$BUILT" 2>&1) || detail_out=""
if ! printf '%s\n' "$detail_out" | grep -q "^Authority=$IDENTITY\$"; then
    echo "ERROR: signed bundle does not report Authority=$IDENTITY; not installing. codesign said:" >&2
    printf '%s\n' "$detail_out" >&2
    exit 1
fi
echo "sign: OK ($verify_out)"

# stage the new bundle into /Applications while the old app still runs, and
# verify the COPY: a failed or truncated cp must never reach the swap step.
# one install at a time: concurrent runs share the staging dir and would
# delete each other's verified bundle (and pkill each other's children).
if ! mkdir "$STAGED.lock" 2>/dev/null; then
    echo "ERROR: another install seems to be running ($STAGED.lock exists); not installing." >&2
    exit 1
fi
ACQUIRED_LOCK=1
echo "stage: $BUILT -> $STAGED"
if ! rm -rf "$STAGED"; then
    echo "ERROR: could not clear the old staging dir $STAGED." >&2
    exit 1
fi
if ! cp -R "$BUILT" "$STAGED"; then
    echo "ERROR: staging the new bundle into /Applications failed; the running app was not touched." >&2
    exit 1
fi
if ! staged_verify_out=$(run_limited 60 codesign -dv --verify "$STAGED" 2>&1); then
    echo "ERROR: staged bundle failed verification; not installing. codesign said:" >&2
    printf '%s\n' "$staged_verify_out" >&2
    exit 1
fi
staged_detail_out=$(run_limited 60 codesign -dv --verbose=4 "$STAGED" 2>&1) || staged_detail_out=""
if ! printf '%s\n' "$staged_detail_out" | grep -q "^Authority=$IDENTITY\$"; then
    echo "ERROR: staged bundle does not report Authority=$IDENTITY; not installing. codesign said:" >&2
    printf '%s\n' "$staged_detail_out" >&2
    exit 1
fi
echo "stage: OK ($staged_verify_out)"
# past this point the EXIT trap may PROMOTE the staged copy if a signal lands
# mid-swap, so only mark it once the copy itself verified
STAGED_OK=1

# DRY_RUN=1 exits here: everything is built, signed, verified and staged, but
# the running player has not been touched.
if [ "${DRY_RUN:-0}" = 1 ]; then
    echo "dry-run: build, sign, verify and stage all passed — stopping before quitting the running app."
    echo "dry-run: re-run without DRY_RUN=1 to install."
    exit 0
fi

# quit the running app gracefully (only if it runs: `quit app id` would launch
# an app that isn't running), wait up to 5 s, then SIGTERM as fallback.
if pgrep -f "$INSTALLED" >/dev/null 2>&1; then
    run_limited 15 osascript -e "quit app id \"$BUNDLE_ID\"" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5; do
        pgrep -f "$INSTALLED" >/dev/null 2>&1 || break
        sleep 1
    done
    if pgrep -f "$INSTALLED" >/dev/null 2>&1; then
        echo "install: app still running after 5 s, sending SIGTERM"
        pkill -f "$INSTALLED" 2>/dev/null || true
        for _ in 1 2 3 4 5; do
            pgrep -f "$INSTALLED" >/dev/null 2>&1 || break
            sleep 1
        done
        if pgrep -f "$INSTALLED" >/dev/null 2>&1; then
            echo "ERROR: app refuses to quit; not touching $INSTALLED" >&2
            exit 1
        fi
    fi
fi

echo "install: swapping staged bundle into $INSTALLED"
# rename-aside swap: two atomic renames, both on the same volume. The EXIT
# trap finishes or rolls back if a signal lands between them.
rm -rf "$INSTALLED_OLD"
if [ -e "$INSTALLED" ]; then
    mv "$INSTALLED" "$INSTALLED_OLD"
fi
mv "$STAGED" "$INSTALLED"
rm -rf "$INSTALLED_OLD"
run_limited 30 open "$INSTALLED" || true
sleep 8
if pgrep -f "$INSTALLED" >/dev/null 2>&1; then
    echo "INSTALLED+RUNNING"
else
    echo "INSTALL FAILED: $INSTALLED is not running 8 s after launch" >&2
    exit 1
fi

echo
echo "== report =="
echo "installed: $INSTALLED"
run_limited 30 codesign -dv --verbose=4 "$INSTALLED" 2>&1 | grep -E '^(Identifier|Authority|TeamIdentifier)=' || true
echo "identity:"
security find-identity -v -p codesigning | grep "$IDENTITY" || true
echo
echo "reminder: a macOS keychain prompt on next launch is normal with a self-signed"
echo "dev identity (\"ytm-rs wants to use your confidential information stored in ...\")."
echo "Pick \"Always Allow\" so the rebuilt app keeps access to its saved state."
