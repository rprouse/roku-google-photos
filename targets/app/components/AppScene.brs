sub init()
    m.slideshow = m.top.FindNode("slideshow")
    m.panel = m.top.FindNode("settingsPanel")
    m.panel.ObserveField("savedSettings", "onPanelSaved")
    m.slideshow.noAlbumMessage = "No photo album selected." + Chr(10) + "Press * on the remote to open settings."
    m.current = invalid
    m.changed = false
end sub

' Saved settings from the main thread, once at startup.
sub onSettings()
    m.current = m.top.settings
    m.panel.settings = m.current
    m.slideshow.settings = m.current
    if m.current.albumUrl = ""
        openSettings()
    else
        m.slideshow.SetFocus(true)
    end if
end sub

sub onPanelSaved()
    m.current = m.panel.savedSettings
    m.top.savedSettings = m.current
    m.changed = true
end sub

sub openSettings()
    m.panel.visible = true
    m.panel.active = true
end sub

sub closeSettings()
    m.panel.visible = false
    m.panel.active = false
    m.slideshow.SetFocus(true)
    if m.changed
        m.changed = false
        m.slideshow.settings = m.current
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.panel.visible
        if key = "back"
            closeSettings()
            return true
        end if
        return false
    end if
    if key = "options"
        openSettings()
        return true
    end if
    ' Back is not handled, so it exits the app.
    return false
end function
