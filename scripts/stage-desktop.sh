#!/usr/bin/env bash
# Stage the same desktop and optional CPU model for live and installed builds.
set -euo pipefail
project=$(cd "$(dirname "$0")/.." && pwd)
assistant=${1:-}
share=layer/usr/share
mkdir -p "$share"/{fancylinux/{icons,wallpapers},applications,kglobalaccel,plasma/plasmoids} layer/etc/xdg/autostart
install -m 0644 "$project/live/"{welcome.py,fancy-welcome.qml,glass.py,Frost.qml} "$share/fancylinux/"
install -m 0644 "$project/live/"{inference.py,notes.py,summary.py,note_browser.py,NotePane.qml,NotePicker.qml} "$share/fancylinux/"
if [[ $assistant == --assistant ]]; then
    install -m 0644 "$project/live/"{control.py,routine.py,Harness.qml} "$share/fancylinux/"
    install -m 0644 "$project/live/"{routing.py,research_query.py,research.py,research_browser.py,Research.qml} "$share/fancylinux/"
    install -m 0644 "$project/live/"{desktop.py,desktop_session.py} "$share/fancylinux/"
    install -m 0644 "$project/live/"{chat.py,profiles.py,local_models.py,agent_runtime.py,ChatPane.qml,AgentsPane.qml,ModelsPane.qml} "$share/fancylinux/"
    bash "$project/scripts/prepare-deepagents.sh" --stage "$share/fancylinux/sdk"
    install -m 0644 "$project/live/org.fancylinux.Harness.desktop" "$share/applications/"
    units=layer/usr/lib/systemd/user
    mkdir -p "$units/timers.target.wants"
    install -m 0644 "$project/live/"fancy-routine.{service,timer} "$units/"
    ln -s ../fancy-routine.timer "$units/timers.target.wants/fancy-routine.timer"
    payload="$project/.local/assistant"
    dest="$share/fancylinux/assistant"
    mkdir -p "$dest/runner"
    install -m 0644 "$payload"/{model.gguf,LICENSE-Qwen3} "$project/live/Studio handoff.md" "$dest/"
    install -m 0644 "$payload"/runner/{LICENSE,*.so,*.so.1} "$dest/runner/"
    install -m 0755 "$payload/runner/llama-completion" "$dest/runner/"
fi
install -m 0644 "$project/live/"{dolphin.qss,kwinrulesrc} "$share/fancylinux/"
install -Dm755 "$project/live/dolphin.sh" layer/usr/local/bin/dolphin
# Keep the same program and arguments when FileManager1 starts Dolphin.
install -Dm644 "$project/live/dolphin.conf" layer/usr/lib/systemd/user/plasma-dolphin.service.d/fancylinux.conf
install -Dm644 "$project/live/org.kde.dolphin.FileManager1.service" "$share/dbus-1/services/org.kde.dolphin.FileManager1.service"
install -m 0644 "$project/artwork/icons/"*.svg "$share/fancylinux/icons/"
install -m 0644 "$project/artwork/wallpapers/"*.jpg "$share/fancylinux/wallpapers/"
install -m 0644 "$project/live/"org.fancylinux.{Launcher,Wallpapers,Browser}.desktop "$share/applications/"
install -m 0644 "$project/live/org.fancylinux.Launcher.desktop" "$share/kglobalaccel/"
if [[ $assistant == --assistant ]]; then
    install -m 0644 "$project/live/org.fancylinux.Harness.desktop" layer/etc/xdg/autostart/
else
    install -m 0644 "$project/live/org.fancylinux.Launcher.desktop" layer/etc/xdg/autostart/
fi
install -Dm644 "$project/live/layout.js" \
    "$share/plasma/look-and-feel/org.kubuntu.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"
cp -R "$project/live/menu" "$share/plasma/plasmoids/org.fancylinux.menu"
if [[ $assistant != --assistant ]]; then
    sed -i '/org\.fancylinux\.Harness/d' "$share/plasma/plasmoids/org.fancylinux.menu/contents/ui/main.qml"
fi
cp -R "$project/live/dock" "$share/plasma/plasmoids/org.fancylinux.dock"
install -m 0644 "$project/live/Frost.qml" "$share/plasma/plasmoids/org.fancylinux.dock/contents/ui/"
cp -R "$project/live/notifications" "$share/plasma/plasmoids/org.fancylinux.notifications"
mkdir -p "$share/kwin/decorations" "$share/konsole" "$share/icons/FancyDusk/places/64"
cp -R "$project/live/window" "$share/kwin/decorations/org.fancylinux.dusk"
# Windows-backed WSL checkouts can report every file as executable. The
# applets and decoration contain data files only, regardless of checkout.
find "$share/plasma/plasmoids/org.fancylinux."{dock,menu,notifications} \
    "$share/kwin/decorations/org.fancylinux.dusk" -type f -exec chmod 0644 {} +
install -Dm644 "$project/live/FancyDusk.colors" "$share/color-schemes/FancyDusk.colors"
install -m 0644 "$project/live/konsole/"FancyLinux.{profile,colorscheme,bash} "$share/konsole/"
install -m 0644 "$project/live/konsole/konsolerc" "$share/fancylinux/"
install -m 0644 "$project/artwork/places/index.theme" "$share/icons/FancyDusk/"
install -m 0644 "$project/artwork/places/"*.svg "$share/icons/FancyDusk/places/64/"
ln -s ../icons/FancyDusk/places/64 "$share/fancylinux/places"
ln -s folder-download.svg "$share/icons/FancyDusk/places/64/folder-downloads.svg"
# Keep a little space between the small Places glyphs and their labels.
small="$share/icons/FancyDusk/places/22"
mkdir -p "$small"
for icon in "$project/artwork/places/"*.svg; do
    sed -e 's|</defs>|</defs><g transform="translate(2 5) scale(0.84)">|' \
        -e 's|</svg>|</g></svg>|' "$icon" > "$small/$(basename "$icon")"
done
ln -s folder-download.svg "$small/folder-downloads.svg"
# Start the desktop directly when the live session is selected.
install -Dm755 "$project/live/start-session.sh" layer/usr/libexec/start-kubuntu-live-env
