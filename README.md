# Album Slideshow and Screensaver for Roku

Two Roku SceneGraph apps, built from shared code, that show photos from a shared Google Photos album:

- **Album Slideshow**: an app you launch from the Home screen. Left/right for previous/next photo, play/pause to pause and resume (a pause icon shows in the lower right), \* for settings, Back to exit. It keeps the Roku screensaver from starting while it runs.
- **Album Screensaver**: a screensaver (no remote control; any button exits it, as with all Roku screensavers).

Both:

- Landscape photos fill the screen (edges may be cropped); portrait and square photos fit top to bottom.
- Settings: album link, display time (5 seconds – 5 minutes), random or album order.
- Photos cross-fade, and the next photo preloads while the current one is shown.

The screensaver-only version is tagged `v1_screensaver`.

## How it gets the photos

Google removed third-party read access to existing albums from the Photos Library API in March 2025, and the Ambient API (built for TVs and photo frames) is limited to partners. Instead, these apps read the album's public share page (`https://photos.app.goo.gl/...`) and extract the image URLs. The album must be shared with "anyone with the link".

This is unofficial: if Google changes the share page format, update `parseAlbum` in `components/AlbumTask.brs`.

## Setup

1. In Google Photos, open the album → **Share** → **Create link**.
2. Install the app or the screensaver (see below) and enter the link in its settings. **Check album** confirms how many photos were found. The Roku mobile app's keyboard can paste the link.
   - App: settings open automatically the first time; afterwards press \*.
   - Screensaver: **Settings → Theme → Screensavers → Album Screensaver → Change screensaver settings**.

## Development

Requires Node.js and Python 3.

```sh
npm install
npm run build:app            # out/app.zip
npm run build:screensaver    # out/screensaver.zip
npm run build                # both
```

To sideload, enable developer mode on the Roku (Home ×3, Up ×2, Right, Left, Right, Left, Right), then create `.secrets/roku.json` (git-ignored):

```json
{ "host": "192.168.x.x", "password": "<dev web server password>" }
```

A Roku holds only one sideloaded app at a time, so installing one target replaces the other. Both use the same settings storage, so the album link carries over.

```sh
python tools/roku.py install app            # or: install screensaver
python tools/roku.py screenshot             # screenshot (only while the dev app is running)
python tools/roku.py keys Down Select       # remote keys via ECP (needs Network access = Permissive)
python tools/console.py 120                 # stream debug consoles (8085 app/settings, 8087 screensaver)
python tools/make_icons.py                  # regenerate icons and splash screen (needs Pillow)
```

`tools/ambient_test.py` is an experiment with the Google Photos Ambient API (OAuth device flow works; the API itself returns 403 without partner program access).

## Layout

| Path | Purpose |
|---|---|
| `components/` | Shared: `Slideshow` (photos, previous/next, pause), `SettingsPanel`, `AlbumTask` (downloads and parses the album page), `ImageUrl.brs` (display and sizing rules) |
| `source/` | Shared: `RunScene` and settings persistence (registry) |
| `targets/app/` | App manifest, `Main()`, `AppScene` (slideshow + settings + screensaver suppression), icons, splash |
| `targets/screensaver/` | Screensaver manifest, `RunScreenSaver()` / `RunScreenSaverSettings()`, scenes, icons |
| `bsconfig.<target>.json` | Build config per target: shared files plus `targets/<target>/` mapped to the package root |

## License

[MIT](LICENSE)
