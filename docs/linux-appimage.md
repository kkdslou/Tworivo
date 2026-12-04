## Linux AppImage preview

Download `Tworivo-Linux-x86_64.AppImage` from the Linux preview release when available. No root installation needed.

```sh
chmod +x Tworivo-Linux-x86_64.AppImage
./Tworivo-Linux-x86_64.AppImage
```

If FUSE mounting fails, run `./Tworivo-Linux-x86_64.AppImage --appimage-extract-and-run` as a normal user. On CachyOS/Arch, the `fuse2` package provides FUSE 2 when required. The image targets x86_64 glibc-based desktop Linux with Ubuntu 22.04 as the build baseline. GTK3, graphics and audio stacks, D-Bus and a running Secret Service-compatible keyring are still needed. Not a guarantee of compatibility with every distro (especially musl/Alpine or ARM). KDE Wayland shortcuts and tray integration depend on the compositor. The encrypted vault remains in the standard user data directory, not in the read-only AppImage mount. Keep backups and use the same desktop user and keyring when upgrading. Check the SHA256 file from Releases. The tar.gz bundle remains a fallback. No AppImage in-place automatic update yet; download a replacement from Releases. Existing Windows and Android releases remain available.
