sub init()
    m.posters = [m.top.FindNode("posterA"), m.top.FindNode("posterB")]
    for each poster in m.posters
        poster.ObserveField("loadStatus", "onLoadStatus")
    end for
    m.message = m.top.FindNode("message")

    m.slideTimer = m.top.FindNode("slideTimer")
    m.slideTimer.ObserveField("fire", "onSlideTimer")
    m.retryTimer = m.top.FindNode("retryTimer")
    m.retryTimer.ObserveField("fire", "onRetryTimer")

    m.fade = m.top.FindNode("fade")
    m.fadeIn = m.top.FindNode("fadeIn")
    m.fadeOut = m.top.FindNode("fadeOut")
    m.fade.ObserveField("state", "onFadeState")

    m.albumUrl = ""
    m.shuffle = true
    m.photos = []
    m.order = []
    m.pos = 0
    m.front = 0          ' index into m.posters of the visible poster
    m.shown = false      ' has the first photo been shown yet
    m.backReady = false  ' hidden poster has finished loading the next photo
    m.timerDone = false  ' current photo has been shown long enough
    m.failures = 0
end sub

sub onSettings()
    s = m.top.settings
    m.albumUrl = s.albumUrl
    m.shuffle = s.shuffle
    m.slideTimer.duration = s.displaySeconds
    if m.albumUrl = ""
        showMessage("No photo album selected." + Chr(10) + "Go to Settings > Theme > Screensavers, select Album Screensaver, then Change screensaver settings.")
    else
        loadAlbum()
    end if
end sub

' ---- Album loading ----

sub loadAlbum()
    m.task = CreateObject("roSGNode", "AlbumTask")
    m.task.albumUrl = m.albumUrl
    m.task.ObserveField("done", "onAlbumLoaded")
    m.task.control = "RUN"
end sub

sub onAlbumLoaded()
    photos = m.task.photos
    if photos = invalid or photos.Count() = 0
        showMessage("Couldn't load the photo album." + Chr(10) + m.task.error)
        return
    end if
    hideMessage()
    m.photos = photos
    m.failures = 0
    ' After a retry the slide timer isn't running, so show the next photo as soon as it loads.
    m.timerDone = true
    buildOrder(-1)
    loadNext()
end sub

' Builds the display order; when shuffling, avoids repeating lastShown first.
sub buildOrder(lastShown as integer)
    n = m.photos.Count()
    m.order = []
    for i = 0 to n - 1
        m.order.Push(i)
    end for
    if m.shuffle and n > 1
        for i = n - 1 to 1 step -1
            j = Rnd(i + 1) - 1
            tmp = m.order[i]
            m.order[i] = m.order[j]
            m.order[j] = tmp
        end for
        if m.order[0] = lastShown
            m.order[0] = m.order[n - 1]
            m.order[n - 1] = lastShown
        end if
    end if
    m.pos = 0
end sub

' ---- Slideshow ----

' Starts loading the next photo into the hidden poster.
sub loadNext()
    if m.pos >= m.order.Count() then buildOrder(m.order[m.order.Count() - 1])
    photo = m.photos[m.order[m.pos]]
    m.pos = m.pos + 1

    back = m.posters[1 - m.front]
    m.backReady = false
    mode = DisplayModeFor(photo)
    uri = ImageUrl(photo, mode)
    back.loadDisplayMode = mode
    if back.uri = uri and back.loadStatus = "ready"
        ' Same image as before (small albums): no load event will fire.
        onBackReady()
    else
        back.uri = uri
    end if
end sub

sub onLoadStatus(event as object)
    back = m.posters[1 - m.front]
    if not event.GetRoSGNode().IsSameNode(back) then return
    status = event.GetData()
    if status = "ready"
        m.failures = 0
        onBackReady()
    else if status = "failed"
        m.failures = m.failures + 1
        if m.failures >= m.photos.Count()
            if not m.shown then showMessage("Couldn't download any photos from the album.")
            ' Re-fetch the album later; image links may have changed.
            m.photos = []
            m.retryTimer.control = "start"
        else
            loadNext()
        end if
    end if
end sub

sub onBackReady()
    m.backReady = true
    if not m.shown or m.timerDone then transition()
end sub

sub onSlideTimer()
    m.timerDone = true
    if m.backReady then transition()
end sub

' Cross-fades from the visible poster to the preloaded one.
sub transition()
    m.timerDone = false
    m.backReady = false
    hideMessage()
    m.fadeOut.fieldToInterp = m.posters[m.front].id + ".opacity"
    m.fadeIn.fieldToInterp = m.posters[1 - m.front].id + ".opacity"
    m.fade.control = "start"
end sub

sub onFadeState()
    if m.fade.state <> "stopped" then return
    m.front = 1 - m.front
    m.shown = true
    m.slideTimer.control = "start"
    loadNext()
end sub

' ---- Messages ----

sub showMessage(text as string)
    m.message.text = text
    m.message.visible = true
    moveMessage()
    m.retryTimer.control = "start"
end sub

sub hideMessage()
    m.message.visible = false
end sub

' Moves the message around so static text doesn't burn in.
sub moveMessage()
    m.message.translation = [Rnd(1920 - 1200) - 1, Rnd(1080 - 240) - 1]
end sub

' Retries the album every minute while showing a message or after failures.
sub onRetryTimer()
    if m.message.visible then moveMessage()
    if m.albumUrl <> "" and m.photos.Count() = 0
        loadAlbum()
    else if m.message.visible
        m.retryTimer.control = "start"
    end if
end sub
