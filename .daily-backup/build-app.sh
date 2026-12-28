#!/bin/zsh
# Build ~/Applications/BorgBackup.app. Rebuilding changes its signature, so
# remove and re-add it under Full Disk Access afterwards.
set -eu
app="$HOME/Applications/BorgBackup.app"
mkdir -p "$app/Contents/MacOS"
cc -Wall -O2 -o "$app/Contents/MacOS/borg-backup" "${0:A:h}/borg-backup.c"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>com.rory.borg-backup</string>
    <key>CFBundleName</key><string>BorgBackup</string>
    <key>CFBundleExecutable</key><string>borg-backup</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
print -r -- "Built $app"
