sub init()
    m.menu = m.top.FindNode("menu")
    m.status = m.top.FindNode("status")
    m.items = m.menu.content
    m.durations = [5, 10, 15, 30, 60, 120, 300]
    m.s = invalid
    m.dlg = invalid
    m.menu.ObserveField("itemSelected", "onItemSelected")
end sub

sub onActive()
    if m.top.active then m.menu.SetFocus(true)
end sub

sub showDialog(dlg as object)
    m.dlg = dlg
    m.top.GetScene().dialog = dlg
end sub

sub onSettings()
    m.s = m.top.settings
    refreshMenu()
end sub

sub save()
    m.top.savedSettings = m.s
    refreshMenu()
end sub

sub refreshMenu()
    if m.s = invalid then return
    if m.s.albumUrl = ""
        link = "Not set"
    else
        link = m.s.albumUrl
        if Len(link) > 60 then link = Left(link, 57) + "..."
    end if
    m.items.GetChild(0).title = "Album link:   " + link
    m.items.GetChild(1).title = "Display time:   " + durationLabel(m.s.displaySeconds)
    if m.s.shuffle
        m.items.GetChild(2).title = "Order:   Random"
    else
        m.items.GetChild(2).title = "Order:   Album order"
    end if
    m.items.GetChild(3).title = "Check album"
end sub

function durationLabel(seconds as integer) as string
    if seconds >= 60 and seconds mod 60 = 0
        minutes = seconds \ 60
        if minutes = 1 then return "1 minute"
        return Str(minutes).Trim() + " minutes"
    end if
    return Str(seconds).Trim() + " seconds"
end function

sub onItemSelected()
    if m.s = invalid then return
    index = m.menu.itemSelected
    if index = 0
        showLinkKeyboard()
    else if index = 1
        showDurationDialog()
    else if index = 2
        m.s.shuffle = not m.s.shuffle
        save()
    else if index = 3
        checkAlbum()
    end if
end sub

' ---- Album link ----

sub showLinkKeyboard()
    dlg = CreateObject("roSGNode", "StandardKeyboardDialog")
    dlg.title = "Album link"
    dlg.message = ["Enter the album's share link, for example https://photos.app.goo.gl/AbCd1234"]
    if m.s.albumUrl = ""
        dlg.text = "https://photos.app.goo.gl/"
    else
        dlg.text = m.s.albumUrl
    end if
    dlg.buttons = ["OK", "Cancel"]
    dlg.ObserveField("buttonSelected", "onLinkButton")
    dlg.ObserveField("wasClosed", "onDialogClosed")
    showDialog(dlg)
end sub

sub onLinkButton()
    dlg = m.dlg
    if dlg.buttonSelected = 0
        m.s.albumUrl = normalizeLink(dlg.text)
        save()
        dlg.close = true
        if m.s.albumUrl <> "" then checkAlbum()
    else
        dlg.close = true
    end if
end sub

function normalizeLink(text as string) as string
    text = text.Trim()
    if text = "" or text = "https://photos.app.goo.gl/" then return ""
    if LCase(Left(text, 4)) <> "http" then text = "https://" + text
    return text
end function

' ---- Display time ----

sub showDurationDialog()
    dlg = CreateObject("roSGNode", "StandardMessageDialog")
    dlg.title = "Display time"
    dlg.message = ["How long should each photo be shown?"]
    labels = []
    for each seconds in m.durations
        labels.Push(durationLabel(seconds))
    end for
    dlg.buttons = labels
    dlg.ObserveField("buttonSelected", "onDurationButton")
    dlg.ObserveField("wasClosed", "onDialogClosed")
    showDialog(dlg)
end sub

sub onDurationButton()
    dlg = m.dlg
    m.s.displaySeconds = m.durations[dlg.buttonSelected]
    save()
    dlg.close = true
end sub

sub onDialogClosed()
    m.menu.SetFocus(true)
end sub

' ---- Check album ----

sub checkAlbum()
    if m.s.albumUrl = ""
        m.status.text = "Set an album link first."
        return
    end if
    m.status.text = "Checking album..."
    m.task = CreateObject("roSGNode", "AlbumTask")
    m.task.albumUrl = m.s.albumUrl
    m.task.ObserveField("done", "onCheckDone")
    m.task.control = "RUN"
end sub

sub onCheckDone()
    photos = m.task.photos
    if photos = invalid or photos.Count() = 0
        m.status.text = "Problem: " + m.task.error
        return
    end if
    landscape = 0
    for each photo in photos
        if photo.width > photo.height then landscape = landscape + 1
    end for
    portrait = photos.Count() - landscape
    m.status.text = "Found " + Str(photos.Count()).Trim() + " photos (" + Str(landscape).Trim() + " landscape, " + Str(portrait).Trim() + " portrait or square)."
end sub
