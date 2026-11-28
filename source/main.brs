' Screensaver entry point (Main() is not allowed in screensavers).
sub RunScreenSaver()
    RunScene("Slideshow")
end sub

' Invoked from Settings > Theme > Screensavers > Change screensaver settings.
sub RunScreenSaverSettings()
    RunScene("Settings")
end sub

' Shows a scene, hands it the saved settings, and persists any settings it
' publishes on its savedSettings field. Registry access stays on this thread.
sub RunScene(name as string)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.SetMessagePort(port)
    scene = screen.CreateScene(name)
    screen.Show()
    scene.ObserveField("savedSettings", port)
    scene.settings = LoadSettings()

    while true
        msg = Wait(0, port)
        msgType = Type(msg)
        if msgType = "roSGScreenEvent"
            if msg.IsScreenClosed() then return
        else if msgType = "roSGNodeEvent"
            if msg.GetField() = "savedSettings" then SaveSettings(msg.GetData())
        end if
    end while
end sub
