#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD="$SCRIPT_DIR/.build"
APPDIR="$BUILD/Amper.AppDir"
OUTPUT="$SCRIPT_DIR/Amper-x86_64.AppImage"
VERSION="${VERSION:-1.0.0}"

LINUXDEPLOY="$BUILD/linuxdeploy-x86_64.AppImage"
LINUXDEPLOY_URL="https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage"

need_cmd() {
    command -v "$1" >/dev/null 2>&1 || {
        echo "Missing required command: $1" >&2
        exit 1
    }
}

download_tool() {
    local url="$1"
    local dest="$2"
    if [ ! -x "$dest" ]; then
        echo "Downloading $(basename "$dest") ..."
        wget -q -O "$dest" "$url"
        chmod +x "$dest"
    fi
}

need_cmd python3
need_cmd wget

echo "==> Cleaning previous AppImage build"
rm -rf "$BUILD"
mkdir -p "$APPDIR/usr/share/amper"
mkdir -p "$APPDIR/usr/lib/amper"

VENV="$APPDIR/usr/lib/amper/venv"
echo "==> Creating portable Python environment"
python3 -m venv --copies "$VENV"
"$VENV/bin/pip" install --upgrade pip wheel
"$VENV/bin/pip" install --no-cache-dir -r "$ROOT/requirements.txt"

echo "==> Copying application files"
cp "$ROOT"/*.py "$APPDIR/usr/share/amper/"
cp -r "$ROOT/assets" "$ROOT/styles" "$APPDIR/usr/share/amper/"
install -Dm755 "$ROOT/setup_permissions.sh" "$APPDIR/usr/share/amper/setup_permissions.sh"

SITE_PACKAGES="$(ls -d "$VENV"/lib/python3.*/site-packages | head -1)"
PYSIDE_QT="$SITE_PACKAGES/PySide6/Qt"

cat > "$APPDIR/AppRun" << EOF
#!/bin/bash
set -e
HERE="\$(dirname "\$(readlink -f "\${0}")")"
VENV="\$HERE/usr/lib/amper/venv"
APP="\$HERE/usr/share/amper"
PY="\$VENV/bin/python3"
SITE="\$(ls -d "\$VENV"/lib/python3.*/site-packages 2>/dev/null | head -1)"

export PYTHONPATH="\$APP\${SITE:+:\$SITE}"
export QT_PLUGIN_PATH="\$SITE/PySide6/Qt/plugins"
export QML2_IMPORT_PATH="\$SITE/PySide6/Qt/qml"
export LD_LIBRARY_PATH="\$HERE/usr/lib:\$SITE/PySide6/Qt/lib:\${LD_LIBRARY_PATH:-}"
export QT_QPA_PLATFORM="\${QT_QPA_PLATFORM:-xcb}"

exec "\$PY" "\$APP/main.py" "\$@"
EOF
chmod +x "$APPDIR/AppRun"

install -Dm644 "$SCRIPT_DIR/amper.desktop" "$APPDIR/amper.desktop"
install -Dm644 "$ROOT/assets/icons/amper.png" "$APPDIR/amper.png"
cp "$APPDIR/amper.png" "$APPDIR/.DirIcon"

download_tool "$LINUXDEPLOY_URL" "$LINUXDEPLOY"

echo "==> Bundling shared libraries"
export LD_LIBRARY_PATH="$PYSIDE_QT/lib:${LD_LIBRARY_PATH:-}"
"$LINUXDEPLOY" \
    --appdir "$APPDIR" \
    --executable "$VENV/bin/python3" \
    --library "$PYSIDE_QT/lib/libQt6Core.so.6" \
    --desktop-file "$APPDIR/amper.desktop" \
    --icon-file "$APPDIR/amper.png" \
    --deploy-deps-only

echo "==> Packing AppImage"
ARCH=x86_64 VERSION="$VERSION" "$LINUXDEPLOY" \
    --appdir "$APPDIR" \
    --desktop-file "$APPDIR/amper.desktop" \
    --icon-file "$APPDIR/amper.png" \
    --output appimage

BUILT="$(find "$BUILD" -maxdepth 1 -name '*.AppImage' -print -quit)"
if [ -z "$BUILT" ]; then
  BUILT="$(find "$SCRIPT_DIR" -maxdepth 1 -name '*.AppImage' -print -quit)"
fi
if [ -z "$BUILT" ]; then
    echo "AppImage was not created." >&2
    exit 1
fi

mv -f "$BUILT" "$OUTPUT"
chmod +x "$OUTPUT"

echo ""
echo "Done: $OUTPUT"
ls -lh "$OUTPUT"
echo ""
echo "Test locally:"
echo "  $OUTPUT"
echo ""
echo "Upload to GitHub Releases:"
echo "  gh release upload v$VERSION \"$OUTPUT\" --clobber"
