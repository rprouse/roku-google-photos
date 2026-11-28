# Album Screensaver for Roku

A Roku SceneGraph screensaver that shows photos from a shared Google Photos album.

- Landscape photos fill the screen (edges may be cropped); portrait and square photos fit top to bottom.
- Settings: album link, display time (5 seconds – 5 minutes), random or album order.
- Photos cross-fade, and the next photo preloads while the current one is shown.

## How it gets the photos

Google removed third-party read access to existing albums from the Photos Library API in March 2025, and the Ambient API (built for TVs and photo frames) is limited to partners. Instead, this screensaver reads the album's public share page (`https://photos.app.goo.gl/...`) and extracts the image URLs. The album must be shared with "anyone with the link".

This is unofficial: if Google changes the share page format, update `parseAlbum` in `components/AlbumTask.brs`.

## Setup

1. In Google Photos, open the album → **Share** → **Create link**.
2. Install the screensaver (see below), then on the Roku go to **Settings → Theme → Screensavers → Album Screensaver → Change screensaver settings** and enter the link. **Check album** confirms how many photos were found. The Roku mobile app's keyboard can paste the link.

## Development

Requires Node.js and Python 3.

```sh
npm install
npm run build        # compiles with BrighterScript to out/album-screensaver.zip
```

To sideload, enable developer mode on the Roku (Home ×3, Up ×2, Right, Left, Right, Left, Right), then create `.secrets/roku.json` (git-ignored):

```json
{ "host": "192.168.x.x", "password": "<dev web server password>" }
```

```sh
python tools/roku.py install        # build and sideload
python tools/roku.py screenshot     # screenshot (only while the dev app is running)
python tools/roku.py keys Down Select   # remote keys via ECP (needs Network access = Permissive)
python tools/console.py 120         # stream debug consoles (8085 settings, 8087 screensaver)
python tools/make_icons.py          # regenerate images/ icons (needs Pillow)
```

`tools/ambient_test.py` is an experiment with the Google Photos Ambient API (OAuth device flow works; the API itself returns 403 without partner program access).

## Layout

| Path | Purpose |
|---|---|
| `manifest` | Screensaver manifest (`screensaver_title`) |
| `source/main.brs` | `RunScreenSaver()` / `RunScreenSaverSettings()` entry points, registry persistence |
| `components/AlbumTask.*` | Downloads and parses the shared album page |
| `components/Slideshow.*` | The screensaver |
| `components/Settings.*` | The settings screen |
| `components/ImageUrl.brs` | Display mode and image sizing rules |

## License

[MIT](LICENSE)
