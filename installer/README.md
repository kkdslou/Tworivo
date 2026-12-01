# Windows test installer

The installer workflow uses the successfully compiled Windows x64 artifact from run 46605140041. Inno Setup packages all Flutter files, SQLite and the Visual C++ runtime. Installation is per-user, with optional desktop shortcut, Start menu shortcut and uninstall entry. The installer is unsigned. The workflow verifies a silent install and uninstall before uploading a prerelease asset. User workspace data is not removed by uninstall. Real application and sync tests remain pending.
