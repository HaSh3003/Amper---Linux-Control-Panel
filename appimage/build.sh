#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD="$SCRIPT_DIR/.build"
TOOLS="$BUILD/tools"
APPDIR="$BUILD/Amper.AppDir"
OUTPUT="$SCRIPT_DIR/Amper-x86_64.AppImage"
VERSION="${VERSION:-1.0.0}"

LINUXDEPLOY="$TOOLS/linuxdeploy-x86_64.AppImage"
LINUXDEPLOY_URL="https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage"
LINUXDEPLOY_APPIMAGE_PLUGIN="$TOOLS/linuxdeploy-plugin-appimage-x86_64.AppImage"
LINUXDEPLOY_APPIMAGE_PLUGIN_URL="https://github.com/linuxdeploy/linuxdeploy-plugin-appimage/releases/download/continuous/linuxdeploy-plugin-appimage-x86_64.AppImage"
export LINUXDEPLOY_PLUGIN_DIR="$TOOLS"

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
rm -rf "$BUILD" "$OUTPUT"
mkdir -p "$TOOLS" "$APPDIR/usr/share/amper" "$APPDIR/usr/lib/amper"

VENV="$APPDIR/usr/lib/amper/venv"
echo "==> Creating portable Python environment"
python3 -m venv --copies "$VENV"
"$VENV/bin/pip" install --upgrade pip wheel
# Essentials only — full PySide6 pulls Oracle/MySQL SQL drivers and WebEngine deps we do not need
"$VENV/bin/pip" install --no-cache-dir "PySide6-Essentials>=6.6.0" "psutil>=5.9.0"

echo "==> Copying application files"
cp "$ROOT"/*.py "$APPDIR/usr/share/amper/"
cp -r "$ROOT/assets" "$ROOT/styles" "$APPDIR/usr/share/amper/"
install -Dm755 "$ROOT/setup_permissions.sh" "$APPDIR/usr/share/amper/setup_permissions.sh"

SITE_PACKAGES="$(ls -d "$VENV"/lib/python3.*/site-packages | head -1)"
PYSIDE_QT="$SITE_PACKAGES/PySide6/Qt"
QT_PLUGINS="$PYSIDE_QT/plugins"

# Whitelist Qt plugins for a plain QWidget + xcb desktop app
KEEP_PLUGINS="platforms xcbglintegrations styles imageformats iconengines"
for d in "$QT_PLUGINS"/*; do
    [ -e "$d" ] || continue
    base="$(basename "$d")"
    case " $KEEP_PLUGINS " in
        *" $base "*) ;;
        *) rm -rf "$d" ;;
    esac
done
find "$QT_PLUGINS/platforms" -name '*.so' ! -name 'libqxcb.so' -delete
for img in libqpdf.so libqwebp.so libqsvg.so libqtga.so libqtiff.so libqmng.so libqicns.so libqwbmp.so; do
    rm -f "$QT_PLUGINS/imageformats/$img"
done
# Qt dev binaries and unused bindings — not needed at runtime
rm -f "$SITE_PACKAGES/PySide6"/{designer,linguist,lrelease,lupdate,shiboken6,qmlcachegen,qmlformat,qmllint,qmlls,qtpy2cpp}
for mod in QtSql QtTest QtQml QtQuick QtQuickWidgets QtNetwork QtDBus QtDesigner QtHelp \
    QtUiTools QtOpenGL QtOpenGLWidgets QtPrintSupport QtXml QtConcurrent QtSvg QtSvgWidgets \
    QtMultimedia QtMultimediaWidgets Qt3DCore Qt3DRender Qt3DInput Qt3DLogic Qt3DExtras \
    QtCharts QtDataVisualization QtLocation QtPositioning QtRemoteObjects QtScxml \
    QtSensors QtSerialPort QtStateMachine QtWebChannel QtWebSockets QtBluetooth QtNfc; do
    rm -f "$SITE_PACKAGES/PySide6/${mod}.abi3.so"
done
rm -f "$SITE_PACKAGES/PySide6/libpyside6qml.abi3.so"
rm -rf "$PYSIDE_QT/qml"

APPRUN_SRC="$BUILD/apprun.sh"

write_apprun() {
cat > "$APPRUN_SRC" << EOF
#!/bin/bash
set -e
HERE="\$(dirname "\$(readlink -f "\${0}")")"
VENV="\$HERE/usr/lib/amper/venv"
APP="\$HERE/usr/share/amper"
PY="\$VENV/bin/python3"
SITE="\$(ls -d "\$VENV"/lib/python3.*/site-packages 2>/dev/null | head -1)"

export PYTHONPATH="\$APP\${SITE:+:\$SITE}"
export QT_PLUGIN_PATH="\$SITE/PySide6/Qt/plugins"
export LD_LIBRARY_PATH="\$HERE/usr/lib:\$SITE/PySide6/Qt/lib:\${LD_LIBRARY_PATH:-}"
export QT_QPA_PLATFORM="\${QT_QPA_PLATFORM:-xcb}"

exec "\$PY" "\$APP/main.py" "\$@"
EOF
chmod +x "$APPRUN_SRC"
cp "$APPRUN_SRC" "$APPDIR/AppRun"
}
write_apprun

install -Dm644 "$SCRIPT_DIR/amper.desktop" "$APPDIR/amper.desktop"
install -Dm644 "$ROOT/assets/icons/amper.png" "$APPDIR/amper.png"
cp "$APPDIR/amper.png" "$APPDIR/.DirIcon"

download_tool "$LINUXDEPLOY_URL" "$LINUXDEPLOY"
download_tool "$LINUXDEPLOY_APPIMAGE_PLUGIN_URL" "$LINUXDEPLOY_APPIMAGE_PLUGIN"

echo "==> Bundling shared libraries"
export LD_LIBRARY_PATH="$PYSIDE_QT/lib:${LD_LIBRARY_PATH:-}"
# python + PySide6 are already in AppDir (venv); deploy-deps-only pulls in their .so deps
"$LINUXDEPLOY" \
    --appdir "$APPDIR" \
    --deploy-deps-only="$VENV/bin/python3" \
    --deploy-deps-only="$SITE_PACKAGES/PySide6/QtWidgets.abi3.so" \
    --deploy-deps-only="$SITE_PACKAGES/PySide6/QtGui.abi3.so" \
    --deploy-deps-only="$SITE_PACKAGES/PySide6/QtCore.abi3.so" \
    --deploy-deps-only="$QT_PLUGINS/platforms/libqxcb.so" \
    --exclude-library='libclntsh*' \
    --exclude-library='libmysqlclient*' \
    --exclude-library='libQt6WebEngine*' \
    --desktop-file "$APPDIR/amper.desktop" \
    --icon-file "$APPDIR/amper.png"

# linuxdeploy may replace AppRun — restore our launcher before packing
write_apprun

echo "==> Packing AppImage"
(
    cd "$BUILD"
    ARCH=x86_64 VERSION="$VERSION" "$LINUXDEPLOY" \
        --appdir "$APPDIR" \
        --custom-apprun "$APPRUN_SRC" \
        --output appimage
)

BUILT="$(find "$BUILD" -maxdepth 1 -name 'Amper*.AppImage' ! -path '*/tools/*' -print -quit)"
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
