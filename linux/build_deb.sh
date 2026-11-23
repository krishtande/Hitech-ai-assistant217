#!/usr/bin/env bash
set -e

# Package HiTech into a .deb file for Debian/Ubuntu
VERSION="1.0.0"
ARCH="amd64"
PKG_DIR="build/linux/deb_pkg"

echo "Building Debian package for HiTech v${VERSION} (${ARCH})..."

rm -rf "${PKG_DIR}"
mkdir -p "${PKG_DIR}/DEBIAN"
mkdir -p "${PKG_DIR}/usr/bin"
mkdir -p "${PKG_DIR}/usr/lib/hitech"
mkdir -p "${PKG_DIR}/usr/share/applications"
mkdir -p "${PKG_DIR}/usr/share/icons/hicolor/512x512/apps"

# Control file
cat <<EOF > "${PKG_DIR}/DEBIAN/control"
Package: hitech
Version: ${VERSION}
Section: utils
Priority: optional
Architecture: ${ARCH}
Maintainer: HiTech Intelligence Systems Inc. <support@hitech-intelligence.internal>
Description: HiTech Sovereign Luxury Artificial Intelligence Assistant
 An executive cross-platform AI assistant featuring on-device encryption,
 daily strategic briefings, cognitive memory graphs, and private knowledge vaults.
EOF

# Copy compiled binaries
cp -r build/linux/x64/release/bundle/* "${PKG_DIR}/usr/lib/hitech/"
ln -sf /usr/lib/hitech/hitech "${PKG_DIR}/usr/bin/hitech"

# Desktop entry & Icon
cp linux/hitech.desktop "${PKG_DIR}/usr/share/applications/"
cp assets/branding/icon_512.png "${PKG_DIR}/usr/share/icons/hicolor/512x512/apps/hitech.png"

# Permissions
chmod -R 755 "${PKG_DIR}/usr/bin"
chmod -R 755 "${PKG_DIR}/usr/lib/hitech"

# Build deb
dpkg-deb --build "${PKG_DIR}" "build/linux/HiTech_v${VERSION}_${ARCH}.deb"
echo "Package generated: build/linux/HiTech_v${VERSION}_${ARCH}.deb"
