// First login in the live session. Plasma owns both panels and their widgets.
getApiVersion(1);

var screens = desktopsForActivity(currentActivity());
for (var i = 0; i < screens.length; ++i) {
    var desktop = screens[i];
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file:///usr/share/fancylinux/wallpapers/Sunset.jpg");
    // Plasma displays PreviewImage in preference to Image while previewing
    // in System Settings. Leave it at the plugin's default ("null").
}

var bar = new Panel;
bar.location = "top";
bar.height = 36;
bar.floating = false;
bar.opacity = "translucent";
var kickoff = bar.addWidget("org.kde.plasma.kickoff");
kickoff.currentConfigGroup = ["General"];
kickoff.writeConfig("icon", "/usr/share/fancylinux/icons/mark.svg");
kickoff.writeConfig("showAppsByName", true);
bar.addWidget("org.fancylinux.menu");
bar.addWidget("org.kde.plasma.panelspacer");
bar.addWidget("org.kde.plasma.systemtray");
var clock = bar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateDisplayFormat", 2);
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "ddd d MMM");
clock.writeConfig("showSeconds", false);

var dock = new Panel;
dock.location = "bottom";
dock.height = 94;
dock.alignment = "center";
dock.lengthMode = "fit";
// The dock draws its own rounded surface and leaves space for the lifted icons.
dock.floating = false;
dock.opacity = "translucent";
dock.addWidget("org.fancylinux.dock");
