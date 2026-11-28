' Slideshow state:
'   m.history  photo indices in the order shown (grows as the slideshow advances,
'              so "previous" can walk back through what was shown)
'   m.bag      upcoming photo indices for the current pass through the album
'   m.cur      position in m.history of the visible photo (-1 before the first)
'   m.backPos  position in m.history loaded/loading in the hidden poster (-1 none)
'   m.target   position the user or timer wants shown next (-1 none)

sub init()
    m.posters = [m.top.FindNode("posterA"), m.top.FindNode("posterB")]
    for each poster in m.posters
        poster.ObserveField("loadStatus", "onLoadStatus")
    end for
    m.front = 0
    m.message = m.top.FindNode("message")
    m.pauseIcon = m.top.FindNode("pauseIcon")

    m.slideTimer = m.top.FindNode("slideTimer")
    m.slideTimer.ObserveField("fire", "onSlideTimer")
    m.retryTimer = m.top.FindNode("retryTimer")
    m.retryTimer.ObserveField("fire", "onRetryTimer")

    m.fade = m.top.FindNode("fade")
    m.fadeIn = m.top.FindNode("fadeIn")
    m.fadeOut = m.top.FindNode("fadeOut")
    m.fade.ObserveField("state", "onFadeState")

    m.task = invalid
    m.albumUrl = ""
    m.shuffle = true
    resetState()
end sub

sub resetState()
    m.slideTimer.control = "stop"
    m.retryTimer.control = "stop"
    m.photos = []
    m.bag = []
    m.history = []
    m.cur = -1
    m.backPos = -1
    m.backReady = false
    m.target = -1
    m.showing = -1
    m.queued = 0
    m.failures = 0
end sub

sub onSettings()
    s = m.top.settings
    resetState()
    m.albumUrl = s.albumUrl
    m.shuffle = s.shuffle
    m.slideTimer.duration = s.displaySeconds
    if m.albumUrl = ""
        showMessage(m.top.noAlbumMessage)
    else
        loadAlbum()
    end if
end sub

' ---- Remote control (app only; the screensaver never has focus) ----

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "right"
        navigate(1)
        return true
    else if key = "left"
        navigate(-1)
        return true
    else if key = "play"
        m.top.paused = not m.top.paused
        return true
    end if
    return false
end function

sub navigate(delta as integer)
    if m.photos.Count() = 0 then return
    if m.fade.state = "running"
        m.queued = m.queued + delta
        return
    end if
    base = m.cur
    if m.target >= 0 then base = m.target
    ' Stop the auto-advance so it can't override this choice; it restarts after the fade.
    m.slideTimer.control = "stop"
    showPos(base + delta)
end sub

sub onPausedChanged()
    m.pauseIcon.visible = m.top.paused
    if m.top.paused
        m.slideTimer.control = "stop"
    else if m.cur >= 0 and m.fade.state <> "running"
        m.slideTimer.control = "start"
    end if
end sub

' ---- Album loading ----

sub loadAlbum()
    if m.task <> invalid then m.task.UnobserveField("done")
    m.task = CreateObject("roSGNode", "AlbumTask")
    m.task.albumUrl = m.albumUrl
    m.task.ObserveField("done", "onAlbumLoaded")
    m.task.control = "RUN"
end sub

sub onAlbumLoaded()
    photos = m.task.photos
    if photos = invalid or photos.Count() = 0
        if m.cur < 0
            showMessage("Couldn't load the photo album." + Chr(10) + m.task.error)
        else
            m.retryTimer.control = "start"
        end if
        return
    end if
    hideMessage()
    m.photos = photos
    m.failures = 0
    m.bag = []
    m.history = []
    m.cur = -1
    m.backPos = -1
    showPos(0)
end sub

' Display order for one pass; when shuffling, avoids repeating lastShown first.
function buildOrder(lastShown as integer) as object
    n = m.photos.Count()
    order = []
    for i = 0 to n - 1
        order.Push(i)
    end for
    if m.shuffle and n > 1
        for i = n - 1 to 1 step -1
            j = Rnd(i + 1) - 1
            tmp = order[i]
            order[i] = order[j]
            order[j] = tmp
        end for
        if order[0] = lastShown
            order[0] = order[n - 1]
            order[n - 1] = lastShown
        end if
    end if
    return order
end function

' Returns the photo at history position p, extending the history as needed.
function photoAt(p as integer) as object
    while p >= m.history.Count()
        if m.bag.Count() = 0
            last = -1
            if m.history.Count() > 0 then last = m.history.Peek()
            m.bag = buildOrder(last)
        end if
        m.history.Push(m.bag.Shift())
    end while
    return m.photos[m.history[p]]
end function

' ---- Slideshow ----

' Shows history position p as soon as it is loaded.
sub showPos(p as integer)
    if p < 0 or m.photos.Count() = 0 then return
    m.target = p
    if m.backPos = p
        if m.backReady then transition()
    else
        loadInto(p)
    end if
end sub

' Loads history position p into the hidden poster.
sub loadInto(p as integer)
    if m.photos.Count() = 0 then return
    photo = photoAt(p)
    back = m.posters[1 - m.front]
    m.backPos = p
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
    if not event.GetRoSGNode().IsSameNode(m.posters[1 - m.front]) then return
    if m.backPos < 0 then return
    status = event.GetData()
    if status = "ready"
        m.failures = 0
        onBackReady()
    else if status = "failed"
        onLoadFailed()
    end if
end sub

sub onBackReady()
    m.backReady = true
    if m.target = m.backPos then transition()
end sub

' Drops a photo that failed to download and moves on to the next one.
sub onLoadFailed()
    m.failures = m.failures + 1
    if m.failures >= m.photos.Count()
        ' Nothing loads: re-fetch the album later (image links may have changed).
        if m.cur < 0 then showMessage("Couldn't download any photos from the album.")
        m.slideTimer.control = "stop"
        m.photos = []
        m.target = -1
        m.backPos = -1
        m.retryTimer.control = "start"
        return
    end if
    p = m.backPos
    m.history.Delete(p)
    m.backPos = -1
    if p < m.cur
        m.cur = m.cur - 1
        if m.target = p then m.target = p - 1
    end if
    if m.target >= 0
        showPos(m.target)
    else
        loadInto(m.cur + 1)
    end if
end sub

sub onSlideTimer()
    if not m.top.paused then showPos(m.cur + 1)
end sub

' Cross-fades from the visible poster to the loaded one.
sub transition()
    m.target = -1
    m.showing = m.backPos
    m.slideTimer.control = "stop"
    hideMessage()
    m.fadeOut.fieldToInterp = m.posters[m.front].id + ".opacity"
    m.fadeIn.fieldToInterp = m.posters[1 - m.front].id + ".opacity"
    m.fade.control = "start"
end sub

sub onFadeState()
    if m.fade.state <> "stopped" then return
    m.front = 1 - m.front
    m.cur = m.showing
    m.backPos = -1
    m.backReady = false
    ' Settings changed or the album failed during the fade.
    if m.photos.Count() = 0 or m.cur < 0 then return
    if not m.top.paused then m.slideTimer.control = "start"

    ' Apply previous/next presses made during the fade, else preload the next photo.
    nextPos = m.cur + m.queued
    m.queued = 0
    if nextPos < 0 then nextPos = 0
    if nextPos <> m.cur
        showPos(nextPos)
    else
        loadInto(m.cur + 1)
    end if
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
