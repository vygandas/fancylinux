#!/bin/sh
# Shared SDDM session for the live image and persistent VM.
export XDG_SESSION_CLASS=user
export XDG_SESSION_DESKTOP=KDE
export DESKTOP_SESSION=plasma
export QT_QPA_PLATFORMTHEME=kde

# Set first-login defaults before Plasma creates panels or starts
# applications. Keep the user's edits across subsequent logins.
config="${XDG_CONFIG_HOME:-$HOME/.config}"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux/glass"
if [ ! -e "$config/fancylinux-initialized" ]; then
    mkdir -p "$config" "$data/applications" "$data/fancylinux/shortcuts" "$HOME/Downloads"
    # Keep the distribution's shortcut files available outside the desktop.
    for link in kubuntu-calamares org.kfocus.web.howtos org.kubuntu.web.home; do
        if [ "$link" = kubuntu-calamares ] && [ -f /cdrom/fancylinux/signing-fingerprint.txt ]; then
            continue
        fi
        if [ -f "$HOME/Desktop/$link.desktop" ]; then
            mv -n "$HOME/Desktop/$link.desktop" "$data/fancylinux/shortcuts/"
        fi
    done
    kwriteconfig6 --file kded6rc --group Module-kded_plasma_welcome --key autoload --type bool false
    kwriteconfig6 --file plasma-welcomerc --group General --key LastSeenVersion 6.6.5
    kwriteconfig6 --file plasma-welcomerc --group General --key ShowUpdatePage --type bool false
    theme=org.kubuntu.desktop
    if [ -f /usr/share/plasma/look-and-feel/org.fancylinux.desktop/metadata.json ]; then
        theme=org.fancylinux.desktop
    fi
    kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage "$theme"
    QT_QPA_PLATFORM=offscreen plasma-apply-colorscheme FancyDusk
    kwriteconfig6 --file kdeglobals --group General --key ColorScheme FancyDusk
    kwriteconfig6 --file kdeglobals --group Icons --key Theme FancyDusk
    kwriteconfig6 --file plasmarc --group Theme --key name breeze-dark
    kwriteconfig6 --file kwinrc --group Windows --key Placement Centered
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme org.fancylinux.dusk
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft XIA
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight M
    if [ ! -e "$config/kwinrulesrc" ]; then
        cp /usr/share/fancylinux/kwinrulesrc "$config/kwinrulesrc"
    fi
    kwriteconfig6 --file dolphinrc --group IconsMode --key IconSize 64
    kwriteconfig6 --file dolphinrc --group IconsMode --key PreviewSize 64
    kwriteconfig6 --file dolphinrc --group General --key ShowSelectionToggle --type bool false
    terminal=org.kde.konsole
    if [ -f /usr/share/konsole/FancyLinuxZsh.profile ] && [ -x /usr/bin/kitty ] && [ -x /usr/bin/zsh ]; then
        terminal=kitty
        kwriteconfig6 --file kdeglobals --group General --key TerminalApplication kitty
        kwriteconfig6 --file kdeglobals --group General --key TerminalService kitty.desktop
        if [ ! -e "$config/konsolerc" ]; then
            sed 's/FancyLinux.profile/FancyLinuxZsh.profile/g' /usr/share/fancylinux/konsolerc > "$config/konsolerc"
        fi
    else
        cp -n /usr/share/fancylinux/konsolerc "$config/konsolerc"
    fi
    kwriteconfig6 --file kwinrc --group Effect-translucency --key MoveResize 95
    kwriteconfig6 --file kwinrc --group Effect-wobblywindows --key WobblynessLevel 0
    example="/usr/share/fancylinux/assistant/Studio handoff.md"
    if [ -f "$example" ]; then
        # Before Plasma's first login xdg-user-dir can return HOME for
        # every folder. Qt will use Documents once the live session starts.
        documents=$(xdg-user-dir DOCUMENTS || true)
        if [ -z "$documents" ] || [ "${documents%/}" = "$HOME" ]; then
            documents="$HOME/Documents"
        fi
        mkdir -p "$documents"
        cp -n "$example" "$documents/"
    fi
    # Preserve the real desktop IDs, launch commands, translations and actions
    # so pinned applications and their open windows stay grouped in the dock.
    for app in org.kde.dolphin:files org.kde.kate:notes "$terminal:terminal" systemsettings:settings; do
        file="${app%:*}.desktop"
        if [ ! -e "$data/applications/$file" ]; then
            sed "0,/^Icon=/{s|^Icon=.*|Icon=/usr/share/fancylinux/icons/${app#*:}.svg|;}" \
                "/usr/share/applications/$file" > "$data/applications/$file"
        fi
    done
    touch "$config/fancylinux-initialized"
fi
if [ "${1:-}" != --defaults ]; then
    exec /usr/bin/startplasma-wayland
fi
