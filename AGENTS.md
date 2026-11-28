# AGENTS.md

Guidance for coding agents working in this repo. See README.md for what the project is and the file layout.

## Two targets, shared code

- `components/` and `source/` are shared. `targets/app/` and `targets/screensaver/` hold each target's manifest, entry point, scenes and images; `bsconfig.<target>.json` maps `targets/<target>/**` onto the package root.
- Keep target-only scenes in `targets/<target>/components/`. The screensaver package must not contain the app's `AppScene` (it has a Video node), and the app must not contain `RunScreenSaver`.
- `Slideshow` is a Group used by both. It only reacts to keys when it has focus, which only `AppScene` gives it. `SettingsPanel` is a Group that opens dialogs on its scene (`GetScene().dialog`) and takes focus when `active` is set.
- The app suppresses the Roku screensaver with a hidden, never-playing `Video` node with `disableScreenSaver="true"` in `AppScene`.

## Build and verify

- `npm install` once, then `npm run build` (or `build:app` / `build:screensaver`) compiles with BrighterScript to `out/app.zip` and `out/screensaver.zip`. Treat any bsc diagnostic as a failure; the build is currently clean.
- There are no unit tests. Verification is on a real Roku:
  - `python tools/roku.py install app|screensaver` builds and sideloads one target. Only one sideloaded app exists at a time, so this replaces the other; both share the "dev" registry, so settings carry over.
  - The app can be launched with `curl -d '' http://<host>:8060/launch/dev` (installing also launches it).
  - `python tools/console.py 300 > out/console.log` (run in the background) streams the debug consoles. Port **8085** is the app and screensaver-settings context, **8087** is the screensaver context. Check it for runtime errors and `sg.scene.bitmap.big` texture warnings.
  - `python tools/roku.py screenshot` then view `out/screenshot.jpg`. Screenshots only work while the dev app itself is running. Roku system menus cannot be captured, and you get a 404 or "Screenshot not ok" otherwise.
  - `python tools/roku.py keys <Key> ...` sends ECP key presses (`Select`, `Down`, `Back`, `Lit_a` for literal characters). The TV must have **Settings > System > Advanced system settings > Control by mobile apps > Network access = Permissive**, or ECP returns 403.
- The screensaver target cannot be launched with ECP `/launch/dev`. A human has to open **Settings > Theme > Screensavers > Album Screensaver** and choose **Change screensaver settings** (runs `RunScreenSaverSettings`) or **Preview** (runs `RunScreenSaver`). Ask the user to do this, then drive it with ECP.
- Device config lives in `.secrets/roku.json` (`host`, `password`). Never commit `.secrets/`.

## Roku screensaver rules (these break publishing or runtime if ignored)

- Entry points are `RunScreenSaver()` and `RunScreenSaverSettings()`. `Main()` / `RunUserInterface()` are prohibited.
- The manifest uses `screensaver_title` and must **not** contain `title`.
- The screensaver scene must not take user input or play video. Input is fine in the settings scene.
- Registry reads and writes happen on the main thread in `source/`. Scenes receive settings through their `settings` field and publish changes on `savedSettings`, which `RunScene` observes and persists. Keep that pattern rather than touching `roRegistrySection` from components.
- Network calls belong in a Task node (see `AlbumTask`), never on the render thread.
- BrightScript identifiers are case-insensitive (`w` and `W` are the same variable), and associative arrays are case-insensitive unless you call `SetModeCaseSensitive()`. Photo URLs are case-sensitive, so dedupe maps must use it.

## Google Photos constraints (don't re-investigate)

- The Photos Library API can no longer read a user's existing albums (scopes removed March 31, 2025).
- The Picker API scope is rejected by the OAuth device (TV) flow (`invalid_scope`), and items must be picked one by one.
- The Ambient API accepts the device flow, but `devices.create` returns 403 without Google Photos partner program acceptance. `tools/ambient_test.py` reproduces this.
- So the app parses the public shared-album page. `parseAlbum` in `components/AlbumTask.brs` matches `["https://lh3.googleusercontent.com/pw/...",width,height`. Fetch with a browser `User-Agent`. If albums stop loading, the page format probably changed. Inspect the HTML with `curl -sL -A "Mozilla/5.0" <share link>`.
- Image sizing uses Google's URL suffixes: `=w1920-h1080-c` center-crops to exactly 1920x1080 (landscape), and `=w1920-h1080` fits within the box (portrait/square). No auth header is needed.
- Untested: very large albums, which may need pagination beyond what the share page embeds.

## Display rules (product requirements)

- Landscape (width > height) fills the screen with `scaleToZoom`, so edges may be cropped.
- Portrait **and square** fit top to bottom with `scaleToFit`.

## Reading Roku docs

- Doc pages return clean Markdown: `curl -s -H 'Accept: text/markdown' https://developer.roku.com/dev/docs/<page>` (e.g. `screensavers`, `developer-setup`). `llms.txt` returns a JS app shell, not an index. The site rate-limits through CloudFront (403), so don't hammer it.
- Official screensaver samples are at `gitlab.com/rokudev/*-screensaver`.

## Windows notes

- `tools/*.py` shell out to `curl`. Use `os.devnull`, not `/dev/null`, in subprocess arguments.
