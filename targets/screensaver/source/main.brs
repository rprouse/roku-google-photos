' Screensaver entry point (Main() is not allowed in screensavers).
sub RunScreenSaver()
    RunScene("SlideshowScene")
end sub

' Invoked from Settings > Theme > Screensavers > Change screensaver settings.
sub RunScreenSaverSettings()
    RunScene("SettingsScene")
end sub
