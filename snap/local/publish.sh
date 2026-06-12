#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

SNAP_FILE="$(ls -1t amper_*.snap 2>/dev/null | head -1 || true)"

if [ -z "$SNAP_FILE" ]; then
    echo "No .snap file found. Build first:"
    echo "  bash snap/local/build.sh"
    exit 1
fi

if ! snapcraft whoami >/dev/null 2>&1; then
    echo "Log in to the Snap Store:"
    snapcraft login
fi

owns_snap() {
    snapcraft names 2>/dev/null | awk 'NR > 1 { print $1 }' | grep -qx "amper"
}

if ! owns_snap; then
    echo "Registering snap name 'amper'..."
    if ! register_out="$(snapcraft register amper --yes 2>&1)"; then
        if echo "$register_out" | grep -q "already_owned"; then
            echo "Snap name 'amper' is already registered to your account."
        else
            echo "$register_out" >&2
            exit 1
        fi
    fi
fi

echo "Uploading $SNAP_FILE ..."
snapcraft upload "$SNAP_FILE" --release=stable

echo ""
echo "Done. Check status:"
echo "  https://snapcraft.io/amper"
snapcraft status amper
