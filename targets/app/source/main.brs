sub Main()
    ' Logged to the debug console (port 8085) to help verify the screensaver stays off.
    print "Screensaver wait time (minutes): "; CreateObject("roAppManager").GetScreensaverTimeout()
    RunScene("AppScene")
end sub
