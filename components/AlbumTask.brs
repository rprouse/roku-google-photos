sub init()
    m.top.functionName = "fetchAlbum"
end sub

sub fetchAlbum()
    photos = []
    err = ""
    url = m.top.albumUrl
    if url = invalid or url = ""
        err = "No album link has been set."
    else
        result = download(url)
        if result.error <> ""
            err = result.error
        else
            photos = parseAlbum(result.body)
            if photos.Count() = 0
                err = "No photos found. Make sure the album is shared with 'anyone with the link'."
            end if
        end if
    end if
    m.top.photos = photos
    m.top.error = err
    m.top.done = true
end sub

function download(url as string) as object
    xfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    xfer.SetUrl(url)
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.EnableEncodings(true)
    ' Google serves the full page (with photo data) to browser user agents.
    xfer.AddHeader("User-Agent", "Mozilla/5.0")
    if not xfer.AsyncGetToString() then return { body: "", error: "Couldn't start the album download." }

    msg = Wait(30000, port)
    if msg = invalid
        xfer.AsyncCancel()
        return { body: "", error: "The album download timed out." }
    end if
    code = msg.GetResponseCode()
    if code <> 200
        reason = msg.GetFailureReason()
        if reason = invalid then reason = ""
        return { body: "", error: "Album download failed (" + Str(code).Trim() + ") " + reason }
    end if
    return { body: msg.GetString(), error: "" }
end function

' The shared-album page embeds each item as ["https://lh3.googleusercontent.com/pw/...",width,height,...
function parseAlbum(html as string) as object
    re = CreateObject("roRegex", "\[""(https://lh3\.googleusercontent\.com/pw/[^""]+)"",(\d+),(\d+)", "")
    seen = {}
    seen.SetModeCaseSensitive()
    photos = []
    for each match in re.MatchAll(html)
        photoUrl = match[1]
        if not seen.DoesExist(photoUrl)
            seen[photoUrl] = true
            photos.Push({ url: photoUrl, width: match[2].ToInt(), height: match[3].ToInt() })
        end if
    end for
    return photos
end function
