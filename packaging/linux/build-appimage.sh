#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
bundle=build/linux/x64/release/bundle
test -x "$bundle/tworivo"
appdir="$root/build/Tworivo.AppDir"
rm -rf "$appdir"
mkdir -p "$appdir/usr/bin"
cp -a "$bundle/." "$appdir/usr/bin/"
cp packaging/linux/AppRun "$appdir/AppRun"
cp packaging/linux/tworivo.desktop "$appdir/tworivo.desktop"
cp assets/tray.png "$appdir/tworivo.png"
ln -s tworivo.png "$appdir/.DirIcon"
chmod +x "$appdir/AppRun"
desktop-file-validate "$appdir/tworivo.desktop"
# Flutter's native libraries use GTK and the host graphics/audio stack.
# Include leaf libraries that often have different package names on distros.
# Do not ship glibc, the dynamic loader, GPU drivers, or replace host GTK.
for soname in libsecret-1.so.0 libsqlite3.so.0 libayatana-appindicator3.so.1 libayatana-indicator3.so.7 libayatana-ido3-0.4.so.0 libdbusmenu-glib.so.4 libdbusmenu-gtk3.so.4 libkeybinder-3.0.so.0; do
  path="$(ldconfig -p | awk -v name="$soname" '$1==name && /x86-64/ && !found {print $NF;found=1}')"
  if [ -n "$path" ] && [ ! -e "$appdir/usr/bin/lib/$soname" ]; then
    cp -L "$path" "$appdir/usr/bin/lib/$soname"
  fi
done
# Keep redistribution notices for the explicitly bundled system libraries.
mkdir -p "$appdir/usr/share/doc"
for pkg in libsecret-1-0 libsqlite3-0 libayatana-appindicator3-1 libayatana-indicator3-7 libayatana-ido3-0.4-0 libdbusmenu-glib4 libdbusmenu-gtk3-4 libkeybinder-3.0-0; do
  if [ -f "/usr/share/doc/$pkg/copyright" ]; then
    mkdir -p "$appdir/usr/share/doc/$pkg"
    cp -L "/usr/share/doc/$pkg/copyright" "$appdir/usr/share/doc/$pkg/copyright"
  fi
done
tool="$RUNNER_TEMP/appimagetool-x86_64.AppImage"
curl --fail --location --retry 3 --output "$tool" https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage
chmod +x "$tool"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$tool" "$appdir" "$root/Tworivo-Linux-x86_64.AppImage"
chmod +x "$root/Tworivo-Linux-x86_64.AppImage"
test -s "$root/Tworivo-Linux-x86_64.AppImage"
