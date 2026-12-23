# Seaglass

A Mac menu bar app that plays keyboard sounds as you type, and its website: https://seaglasskeys.web.app

## See the website on your computer

```bash
cd site && python3 -m http.server 8000
```

Then open http://localhost:8000. There is nothing to install. Edit a file, refresh, and you see the change. Presses of Download are only counted on the real site, so the counter shows an error in the console here. That is expected.

## Build the Mac app

Needs macOS 14 or later and Xcode or its command line tools.

```bash
cd app && ./build.sh
```

This makes `app/build/Seaglass.app` for testing on your own Mac. Turn it on under System Settings > Privacy & Security > Input Monitoring to hear it in other apps.

## Send changes back

1. Press **Fork** at the top of the GitHub page.
2. Make your changes in your copy.
3. Press **Contribute**, then **Open pull request**.

## What is where

| Folder | What it holds |
| --- | --- |
| `site/` | The website: plain HTML, CSS and JavaScript |
| `app/` | The Mac app, in Swift. `Main.swift` is the menu, `Welcome.swift` the first window, `Mixer.swift` the sound, `Listener.swift` the key presses |
| `counter/` | The download counter, a Cloudflare Worker. It stores totals only |
| `tools/` | Scripts that cut the recordings and draw the icon |

`app/release.sh` and publishing need the owner's Apple, Firebase and Cloudflare accounts.

## Sounds and photos

All sounds are CC0 recordings from Freesound, and the photos are CC0. The people who made them are credited at the bottom of the website.
