# Android changes since the iOS plan, and what iOS does

Written 4 Dec 2026. The iOS plan (docs/PLAN.md) matched Android 1.6.5. Android has since shipped
1.6.6 to 1.6.63 (pocket-xr/pocket-xr PRs 120 to 255, 20 Nov to 4 Dec 2026). Each change was read
from Android's CHANGELOG, PR text and code, and checked against this repo. iOS 0.2.0 brings in every
change that applies. Its checks run in CI (Checks/*.swift and the Simulator); **none of it has been
tried on an iPhone or iPad with glasses yet**.

## Brought to iOS in 0.2.0

### Head tracking and the glasses

| Android | Change | iOS 0.2.0 |
|---|---|---|
| 1.6.28 | Recenter puts windows where you look, at any nod (no 15 degree rule) | Done (HeadFusion.recentreTiltMinDeg 0) |
| 1.6.32 | Recenter lying back keeps the windows upright | Done (a half turn when the head is past straight up) |
| 1.6.33 | Gravity levels the view gently while the start's check waits | Not needed: iOS fusion always levels from gravity |
| 1.6.20, 1.6.23 | Known models' axes never changed by the gravity check | Not needed: the user's pick already wins over gravity on iOS |
| 1.6.24 | One Pro and One Pro+ start from their usual sensor tilt | Done: separate picks in the setup check, with each one's mount |
| 1.6.12, 1.6.17 | Taps on the glasses, with a sensitivity slider | Done (TapReader, from the Mac) |
| 1.6.29 | A 1S that restarts when Ultrawide turns on: Steady mode ends and is forgotten | Done (SettingsControl) |
| 1.6.38 | Steady mode on and straight off no longer leaves Ultrawide on | Done (SettingsControl) |
| 1.6.40 | The 3D button follows what the glasses show | Not needed: iOS draws 2D and follows the display's shape |

### The Space

| Android | Change | iOS 0.2.0 |
|---|---|---|
| 1.6.29, 1.6.33, 1.6.34 | The launcher fits the view, and Recenter brings it fully in front | Done |
| 1.6.53 | With the launcher open, nearer windows fade and the pointer goes through them | Done |
| 1.6.58 | The cursor on the launcher's plane in 3D | Not needed: iOS puts the pointer at the hovered window's distance |
| 1.6.35 | One line notices stay inside smaller views | Done (SpaceView notices) |
| 1.6.37, 1.6.41 | Wallpapers: four scenes or your own picture, kept level after a tilted recenter | Done: the same painter (Wallpaper.swift), drawn with Metal |
| 1.6.20 | Windows in the Space, 6 to 12 | Done |
| 1.6.61 | Size and distance of new windows, with Reset | Done |
| 1.6.38 | "What the buttons do" guide, first time and from Settings | Done |
| 1.6.29 | German "Lock" reads "Fixieren", not the phone's lock screen | Done |

### PC screens

| Android | Change | iOS 0.2.0 |
|---|---|---|
| 1.6.20 | Up to six PC screens | Done: six copies of Moonlight's core |
| 1.6.14 | Screen size per PC screen | Done (Settings, PC screens) |
| 1.6.51 | Screen: A new one, or Its own | Done (Settings, PC screens) |
| 1.6.52 | A host another PC screen already uses is refused | Done, for a typed address (finding skips used hosts already) |
| 1.6.48 | A new device's first connect waits for the helper's rights | Already so: pairing waits up to 10 minutes for the PIN |
| 1.6.59 | Tip for laggy PC screens over Tailscale | Done: shown once when the link to a Tailscale address is poor |
| 1.6.54 | Each usual port asked when the helper names none | Done, 53989 added |

### Older gaps (from before 1.6.5)

| Android | Change | iOS 0.2.0 |
|---|---|---|
| 0.5.24 | Fit video: 16:9 at the window's height, a phone's width of page, remembered for the site | Done (a web window's key) |
| 0.5.37 to 1.6.63 | Immersive: the window a movie screen in 90 % of the view, the others fade | Done, flat (iOS draws windows flat) |
| Pocket mode | A black, locked phone screen while the glasses keep running | Done; whether iOS keeps the glasses' picture with the phone's screen at its lowest brightness is untested |

## Already on iOS before 0.2.0

Readability (1.6.4), the Space opening with the launcher (1.6.38), the version in Settings (1.6.50),
the usual PC ports (1.6.54).

## Not for iOS

- **Apps that protect their video, DeX, the add-on, Shizuku** (Netflix full screen, title bars,
  Restricted settings, Install add-on, Back loops, browsers saved as protected): 1.6.8, 1.6.13,
  1.6.15, 1.6.16, 1.6.19, 1.6.21, 1.6.22, 1.6.27, 1.6.33 (Netflix parts), 1.6.35, 1.6.36,
  1.6.41 to 1.6.47, add-on 1.3 to 1.3.3, 1.6.53 (DeX 3D size), 1.6.60, 1.6.63 (Back loop,
  browsers). iOS has no other apps in windows.
- **Apps moved back to their windows** (Outlook, Teams): 1.6.59, 1.6.62. Same reason.
- **USB HID glasses** (VITURE first generation and Pro 2, RayNeo, Air 2 Ultra camera): 1.6.5 to
  1.6.11, 1.6.18, 1.6.21, 1.6.23, 1.6.25, 1.6.30, 1.6.31, 1.6.50, 1.6.59 (roll), 1.6.63 (Pro 2).
  iPhone apps cannot read USB HID.
- **Hand tracking** (calibration removed, steadier aim, GPU): 1.6.2, 1.6.6, 1.6.61, 1.6.63. iOS has
  no camera path to the glasses.
- **Curve** (a tap per step, Immersive's curve): 1.6.28, 1.6.63. iOS draws windows flat
  (docs/STATUS.md).
- **Google Play and Android builds** (Play tip, R8 keeps, boot camera rule, old add-on, landscape
  not required): 1.6.2, 1.6.3, 1.6.6, 1.6.26, 1.6.39, 1.6.49, 1.6.57.
- **Android XR puck** (its home, PC VR there): 1.6.48, 1.6.56. Each PC screen's own log (1.6.55):
  iOS runs them in one process with one log. Plain glasses display on replug (1.6.61).
- **Away from home through the Tailscale app** (Android finds the PC's Tailscale name itself): iOS
  connects to a Tailscale address typed in, and shows the relay tip.
