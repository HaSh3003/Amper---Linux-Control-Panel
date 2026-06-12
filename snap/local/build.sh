#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

echo "Cleaning previous build..."
sudo snapcraft clean 2>/dev/null || true

echo "Building amper snap (requires sudo)..."
sudo snapcraft pack --destructive-mode

ls -lh amper_*.snap
echo ""
echo "Build done. Upload with:"
echo "  bash snap/local/publish.sh"
