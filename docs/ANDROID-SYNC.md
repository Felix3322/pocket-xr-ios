# Android changes since the iOS plan, and what iOS needs

Written 4 Dec 2026. The iOS plan (docs/PLAN.md) matched Android 1.6.5. Android has since shipped
1.6.6 to 1.6.63 (pocket-xr/pocket-xr PRs 120 to 255, 20 Nov to 4 Dec 2026). Each change is read
from Android's CHANGELOG and PR text and checked against this repo's code. Nothing below is built yet.

## To bring to iOS (missing now)

### Head tracking and the glasses (works only where iOS reaches the glasses' USB link)

| Android | Change | iOS now |
|---|---|---|
| 1.6.28 | Recenter puts windows where you look, at any nod (no 15 degree rule) | Still has the 15 degree rule (HeadPose.recentre) |
| 1.6.32 | Recenter lying back keeps the windows upright | Missing |
| 1.6.33 | Gravity levels the view gently while the start's check waits (no tilted start while moving) | To check against HeadFusion |
| 1.6.20, 1.6.23 | Known models' axes are never changed by the gravity check (lying back); saved bias turned back | iOS 0.1.1 picks Aura or One from gravity, so the same guard is needed |
| 1.6.24 | One Pro and One Pro+ start from their usual sensor tilt | The setup check has one "One, One Pro, 1S" choice; needs separate picks |
| 1.6.12, 1.6.17 | Taps on the glasses (two to recenter, three for the launcher), with a sensitivity slider | Missing |
| 1.6.29 | A 1S that restarts when Ultrawide turns on: Steady mode ends and is forgotten | Missing (SettingsControl) |
| 1.6.38 | Steady mode on and straight off no longer leaves Ultrawide on (blank view) | Missing (SettingsControl) |
| 1.6.40 | The 3D button goes by what the glasses show; the glasses' own 3D switch is followed; 3D asked again after a reconnect | Missing |

### The Space

| Android | Change | iOS now |
|---|---|---|
| 1.6.29, 1.6.33, 1.6.34 | The launcher opens far enough to fit the view, and Recenter brings it fully in front | Missing |
| 1.6.53, 1.6.58 | With the launcher open, closer windows fade; the cursor sits on the launcher's plane in 3D | Missing |
| 1.6.35 | One line notices stay inside smaller views | To check |
| 1.6.37, 1.6.41 | Wallpapers (four scenes or your own picture, 360 or a big screen), kept level after a tilted recenter | Missing |
| 1.6.20 | Windows in the Space, a slider from 6 to 12 | Fixed at 8 |
| 1.6.61 | Size (50 to 200 %) and distance (0.5 to 5 m) of new windows, with Reset | Missing |
| 1.6.38 | "What the buttons do": the trackpad's guide, first time and from Help | Missing |
| 1.6.29 | German "Lock" reads "Fenster fixieren", not the phone's lock screen | To check in Localizable.xcstrings |

### PC screens

| Android | Change | iOS now |
|---|---|---|
| 1.6.20 | Up to six PC screens | Three |
| 1.6.14 | Screen size per PC screen: Window, 1920 x 1080, 1920 x 1200, 2560 x 1600 | Missing |
| 1.6.51 | Screen: A new one, or Its own (the computer's main screen) | Missing |
| 1.6.52 | A host another PC screen already uses is refused, with how to add screens | Missing |
| 1.6.48 | A new device's first connect waits for the PC helper's rights (no second Connect) | To check |
| 1.6.59 | Tip for laggy PC screens over Tailscale (relayed; UPnP or NAT-PMP) | Missing |
| 1.6.54 | Each usual port asked when the helper names none | Already there (PcScreen.swift); add 53989 for six screens |

## Already on iOS

Readability (1.6.4), the Space opening with the launcher (1.6.38), the version in Settings (1.6.50),
the usual PC ports (1.6.54, see above).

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

## Older gaps found while checking

From before 1.6.5, marked Same in docs/PLAN.md but not built:

- **Fit video and Immersive** window buttons (Android 1.6.1 made Immersive fill about 90 % of the
  view at the window's own height).
- **Pocket mode** (phone in the pocket). Whether the glasses keep the picture with the phone's
  screen blanked is untested.
