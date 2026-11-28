' Settings persistence (registry section "settings").

function DefaultSettings() as object
    return {
        albumUrl: ""
        displaySeconds: 10
        shuffle: true
    }
end function

function LoadSettings() as object
    s = DefaultSettings()
    reg = CreateObject("roRegistrySection", "settings")
    if reg.Exists("albumUrl") then s.albumUrl = reg.Read("albumUrl")
    if reg.Exists("displaySeconds")
        n = reg.Read("displaySeconds").ToInt()
        if n > 0 then s.displaySeconds = n
    end if
    if reg.Exists("shuffle") then s.shuffle = (reg.Read("shuffle") = "true")
    return s
end function

sub SaveSettings(s as object)
    if s = invalid then return
    reg = CreateObject("roRegistrySection", "settings")
    reg.Write("albumUrl", s.albumUrl)
    reg.Write("displaySeconds", Str(s.displaySeconds).Trim())
    if s.shuffle
        reg.Write("shuffle", "true")
    else
        reg.Write("shuffle", "false")
    end if
    reg.Flush()
end sub
