#!/bin/sh
# bridge.sh - receives a bankid:// URI from the url-dispatcher and forwards
# it into the Waydroid container so the BankID Android app can handle it.

set -eu

LOGFILE="$HOME/.cache/bankidbridge.log"
mkdir -p "$(dirname "$LOGFILE")"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOGFILE"
}

URI="${1:-}"

if [ -z "$URI" ]; then
    log "No URI received, aborting."
    exit 1
fi

log "Received URI: $URI"

# Fallback package to target explicitly if generic intent resolution fails.
ANDROID_PACKAGE="com.bankid.bus"

is_waydroid_running() {
    waydroid status 2>/dev/null | grep -qi "RUNNING"
}

start_waydroid_session() {
    log "Waydroid session not running, starting it..."
    sudo waydroid session start >/dev/null 2>&1 &

    i=0
    while [ "$i" -lt 30 ]; do
        if is_waydroid_running; then
            log "Waydroid session is up."
            return 0
        fi
        sleep 1
        i=$((i + 1))
    done

    log "ERROR: Waydroid session did not start within 30 seconds."
    return 1
}

if ! is_waydroid_running; then
    start_waydroid_session || exit 1
fi

log "Dispatching intent to Android via 'waydroid shell am start'..."

if sudo waydroid shell -- am start -a android.intent.action.VIEW -d "$URI" >>"$LOGFILE" 2>&1; then
    log "Intent dispatched successfully (resolved automatically by Android)."
    exit 0
fi

log "Generic intent resolution failed, retrying restricted to package $ANDROID_PACKAGE..."

if sudo waydroid shell -- am start -a android.intent.action.VIEW -d "$URI" -p "$ANDROID_PACKAGE" >>"$LOGFILE" 2>&1; then
    log "Intent dispatched successfully to $ANDROID_PACKAGE."
    exit 0
fi

log "ERROR: Failed to launch $ANDROID_PACKAGE with URI $URI"
exit 1
