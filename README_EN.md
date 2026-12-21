# HanTtak

**Korean ↔ English. One dedicated key.**

Turn Right ⌘ into your Hangul key. Set it up, then quit the app.

A free macOS utility for making Right Command, Option, Caps Lock and other supported keys a dedicated Korean/English toggle. Keep your existing input method.

[Try the interactive preview](https://hkc.hulryung.com/?lang=en#try) · [Download the latest release](https://github.com/hulryung/HangulKeyChanger/releases/latest)

```bash
brew install --cask hulryung/tap/hangulkeychanger
```

![macOS](https://img.shields.io/badge/macOS-14%2B-blue)
![Swift](https://img.shields.io/badge/Swift-5.0-orange)
![License](https://img.shields.io/badge/License-MIT-green)

> [한국어 README](README.md)

<p align="center">
  <img src="screenshot_en.png" alt="HanTtak" width="400">
</p>

## Why?

Switching between Korean and English on macOS has always been awkward:

- You want a familiar toggle key instead of **Caps Lock**
- **Fn key** placement varies by keyboard and feels unnatural
- If you're used to **Windows keyboards**, you expect a dedicated toggle key on the right side

[Karabiner-Elements](https://karabiner-elements.pqrs.org/) is a general-purpose tool for advanced remapping. This project focuses on assigning one dedicated input toggle key.

**HanTtak** takes a different approach — it uses only the built-in macOS `hidutil` command. No drivers, no kernel extensions, and by default no background process. Lightweight and safe.

## Features

- **Remap any key** — Right Command, Caps Lock, or any key of your choice
- **One-click setup** — A single button configures both key mapping and system shortcut, no admin password required
- **Persists after reboot** — Registered as a login item, applied automatically at boot
- **No app needed after setup** — Close the app and the key mapping keeps working
- **Optional instant switch** (v2.6.0+) — Switches the moment the key goes down, even on a long press. HanTtak keeps running in the background while this option is on
- **Bilingual UI** — Switch between Korean and English instantly with the KO/EN toggle
- **No drivers or kernel extensions** — Only instant switch needs Accessibility access

## Install

The app was renamed from **Hangul Key Changer to HanTtak (한영딱)** in v2.6.0. The Homebrew cask name is still `hangulkeychanger`. If you installed an earlier version from the DMG, disable the mapping and quit the old app, delete `Hangul Key Changer.app`, then install the new one.

### Homebrew (Recommended)

```bash
brew install --cask hulryung/tap/hangulkeychanger
```

> **Upgrading from v2.3.0 or earlier?** The app was renamed, so `brew upgrade` may fail. In that case, uninstall and reinstall:
> ```bash
> brew uninstall --cask hangulkeychanger --force
> brew install --cask hulryung/tap/hangulkeychanger
> ```

### DMG Download

Download the latest DMG from [Releases](https://github.com/hulryung/HangulKeyChanger/releases), open it, and drag the app to `/Applications`.

The app is signed with Developer ID and notarized by Apple — no security warnings.

## Usage

1. Launch the app
2. Click **Change** to pick your toggle key (default: Right Command)
3. Click **Enable**
4. Done — the selected key now toggles Korean/English input

<p align="center">
  <code>Right Command ⌘</code> → Input source toggle
</p>

The key mapping continues to work even after you quit the app. It is automatically reapplied after a reboot.

### Instant switch (optional)

By default the key switches only on a short tap. A long press is ignored, because the macOS input source shortcut does not switch on a long press.

From v2.6.0 you can turn on **“Switch instantly, even on a long press”** in the app. The key then switches the moment it goes down.

| | Default | Instant switch |
| --- | --- | --- |
| Switches | On a short tap | The moment the key goes down |
| Long press | Ignored | Switches |
| HanTtak process | Not needed after setup | Keeps running in the background |
| Accessibility | Not needed | Required |

- Allow HanTtak in System Settings → Privacy & Security → Accessibility, then turn the option on again. Without permission, HanTtak uses the default shortcut.

- With the option on, closing the window hides the Dock icon and leaves the app running. Open the app again to show the window.
- If you quit the app with `⌘Q` while the option is on, **the switch key stops working** until you open the app again.
- If the login item is allowed, the app starts without a window at login.

## Before installing

- Add Korean and English input sources first. The app uses macOS’s “Select the previous input source” shortcut.
- The selected key becomes a dedicated toggle. Use Left Command for shortcuts if you remap Right Command. Separate tap/hold actions are not supported. By default a long press does not switch; turn on the instant switch option if you want it to.
- This does not replace your input method or guarantee a fix for switching lag or text composition issues.
- From v2.6.0, existing `hidutil` user mappings are kept: the app adds only its own entry, tells you what will change before enabling, and on disable removes only that entry and puts back your previous input source shortcut. v2.4.0 and earlier replace the mapping list, clear it on disable and set the shortcut to Control+Space.
- If switching stops after login, check that the login item is allowed and reopen the app.

## Share your keyboard setup

[Report an issue](https://github.com/hulryung/HangulKeyChanger/issues/new) with your **macOS version, keyboard model and connection, selected key, and reproduction steps**. Working configurations are welcome too.

Choose a key in the [preview](https://hkc.hulryung.com/?lang=en#try) and copy its layout link to share it. The link previews a layout; it does not configure the app.

## Uninstall

1. Click **Disable** in the app to remove the key mapping
2. Delete the app

If installed via Homebrew:
```bash
brew uninstall hangulkeychanger
```

## How It Works

HanTtak operates in three steps:

1. **Key remapping**: Uses macOS built-in `hidutil` to remap your chosen key to F18
2. **System shortcut**: Sets the "Select previous input source" shortcut to F18 via symbolic hotkeys
3. **Persistence**: Registers as a login item via `SMAppService` so the mapping survives reboots

With the instant switch option on, the key is mapped to F19 instead, and HanTtak handles F19 as a global hotkey and sends one short F18 tap per press. macOS handles the input source change in both modes.

No external drivers or kernel extensions. No background process unless you turn on instant switch. Just native macOS mechanisms.

### Tech Stack

| Component | Technology |
|---|---|
| Language | Swift 5 |
| UI Framework | AppKit (pure Cocoa) |
| Key Mapping | `hidutil` (HID Usage Table) |
| Persistence | SMAppService (Login Item) |
| Requirements | macOS 14.0 Sonoma or later |
| Signing | Developer ID + Apple Notarization |

## Use It Freely

Neither mode needs Input Monitoring or an admin password. Only instant switch requires Accessibility access to send F18.

The source code is released under the MIT License — feel free to use and modify it however you like.

## Build from Source

```bash
git clone https://github.com/hulryung/HangulKeyChanger.git
cd HangulKeyChanger
xcodebuild -scheme HangulCommandApp build
```

## Changelog

### v2.4.0
- Changed from menu bar app to standalone app
- Enable without admin password (using SMAppService)
- Added in-app KO/EN language switching
- Added About panel and menu bar
- Added footer with version, website/GitHub/X links
- Renamed app to "Hangul Key Changer"

### v2.3.1
- Included app icon in build artifacts

### v2.3.0
- Dark mode support
- Code quality improvements and notarization readiness

## License

[MIT](LICENSE)

## Links

- [Website](https://hkc.hulryung.com)
- [GitHub](https://github.com/hulryung/HangulKeyChanger)
- [X (Twitter)](https://x.com/hulryung)

---

<div align="center">

We still love Sebulsik (3-set Korean keyboard layout).

[![Buy Me A Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-☕-yellow)](https://buymeacoffee.com/hulryung)

</div>
