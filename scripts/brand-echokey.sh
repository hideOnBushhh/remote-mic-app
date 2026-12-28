#!/bin/zsh
set -euo pipefail
root="${0:A:h:h}"
app="$1/Contents"
resources="$app/Resources"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir "$work/EchoKey.iconset"
xcrun swift "$root/scripts/echokey-icon.swift" "$work/EchoKey.iconset"
iconutil -c icns "$work/EchoKey.iconset" -o "$resources/AppIcon.icns"
cp "$work"/StatusIcon*.png "$resources/"
mkdir -p "$resources/AppIcons"
cp "$work/EchoKey.iconset/icon_512x512@2x.png" "$resources/AppIcons/standard.png"
python3 - "$app" <<'PY'
import sys,plistlib,re
from pathlib import Path
app=Path(sys.argv[1])
p=app/'Info.plist'
info=plistlib.loads(p.read_bytes())
for k in ['CFBundleDocumentTypes','UTExportedTypeDeclarations','CFBundleURLTypes','HardwareAnnouncementURL','SUFeedURL']:
    info.pop(k,None)
info.update(CFBundleName='EchoKey',CFBundleDisplayName='EchoKey',CFBundleExecutable='EchoKey',
            CFBundleIdentifier='io.github.hideonbushhh.EchoKey',SUEnableAutomaticChecks=False)
for k in ('NSAppleEventsUsageDescription','NSLocalNetworkUsageDescription'):
    info[k]=info[k].replace('SayAll','EchoKey')
p.write_bytes(plistlib.dumps(info))
for p in (app/'Resources').glob('*.lproj/*.strings'):
    cn=p.parent.name.startswith('zh')
    def label(m):
        value=m[2].replace('无线麦 SayAll','声键 EchoKey').replace('SayAll 虚拟麦克风','MiRemoteV 2ch').replace('SayAll virtual microphone','MiRemoteV 2ch')
        if 'settings.application.tagline' in m[1]:
            value='小米遥控器 · 听写与语音操控' if cn else 'Remote dictation and voice control'
        elif not any(word in value for word in ('https://','MiRemoteV','SayAll.app','SayAll on','Apple Watch','iPhone')):
            value=value.replace('SayAll','EchoKey')
        return m[1]+value+'";'
    p.write_text(re.sub(r'^("[^"]+"\s*=\s*")(.*)";$',label,p.read_text(),flags=re.M))
for p in (app/'Resources/AppIcons').glob('*.png'):
    if p.name!='standard.png': p.unlink()
for p in (app/'Resources').glob('community-help-*-qr.png'): p.unlink()
(app/'MacOS/RemoteMic').rename(app/'MacOS/EchoKey')
PY
for strings in "$resources"/*.lproj/*.strings; do plutil -lint "$strings" >/dev/null; done
