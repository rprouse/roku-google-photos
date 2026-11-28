' Display rules: landscape photos fill the screen (edges may be cropped),
' portrait and square photos fit top to bottom.
function DisplayModeFor(photo as object) as string
    if photo.width > photo.height then return "scaleToZoom"
    return "scaleToFit"
end function

' Builds a screen-sized image URL. Google's "=wW-hH" suffix returns an image
' that fits within W x H; adding "-c" center-crops to exactly W x H, which
' matches scaleToZoom and avoids downloading pixels that would be cut off.
function ImageUrl(photo as object, mode as string) as string
    if mode = "scaleToZoom" then return photo.url + "=w1920-h1080-c"
    return photo.url + "=w1920-h1080"
end function
