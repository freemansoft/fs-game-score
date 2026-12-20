# Files supporting App Store submission

This directory should contain information used to support the app store information and previews

## Screen shots

[developer app store connect screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)

### Generating screenshots

Run `bash app_store/generate-screenshots.sh` on a macOS host (or pass any of
`iphone ipad macos`). It drives
[app_store_screenshots_test.dart](../integration_test/app_store_screenshots_test.dart)
with `flutter drive` and writes store-sized PNGs, light theme with no debug
banner, to `<platform>/generated/`:

| Platform | Device                           | Sizes                     |
| -------- | -------------------------------- | ------------------------- |
| iPhone   | iPhone 14 Plus simulator (6.5")  | 1284x2778 and 2778x1284   |
| iPad     | iPad Air 13-inch (M3) simulator  | 2048x2732 and 2732x2048   |
| macOS    | macOS desktop                    | 2560x1600                 |

Screens, numbered in suggested App Store order:

1. `01-start`: start screen with Wizard selected
2. `02-game-modes`: game mode list open (iPhone landscape shows the first 7 of
   12; every other size shows all 12)
3. `03-scores`: general scoring table
4. `04-wizard-editor`: Wizard bid/tricks round editor
5. `05-wizard-scores`: Wizard score table
6. `06-phase10-editor`: Phase 10 round editor (score and phase)
7. `07-french-driving-editor`: Mille Bornes (French Driving) round editor
8. `08-player-editor`: Phase 10 player name and phases editor
9. `09-live-share-host`: Live share host dialog (iPhone and iPad only; the
   session is simulated, so no server or LAN advertising is started)

The Live share observer screen needs a second device connected to a host, so it
is not generated: keep `LiveShare Observer Portrait Light.png` in the `iphone`
and `ipad` folders as the 10th screenshot (App Store Connect allows 10 per
device size).

Missing simulators are created automatically. Landscape images are rendered at
the landscape size, so no simulator rotation is needed. Images show the app
only, without the iOS status bar. To change what is shown, edit the screenshot
test.

### IPhone

Requires 6.5" display.  Screen shots taken of simulator with iphone 13 Pro Max.

Screen shots for store submission in iphone directory.

App Preview captured in simulator landscape mode using simulator.

IPhone app preview recordings must be resized to 1920x886 and a blank audio track added using ffmpeg installed with `brew install ffmpeg`

- `ffmpeg -f lavfi -i anullsrc=channel_layout=stereo:sample_rate=44100 -i Freemans\ Game\ Score\ -\ iPhone\ 13\ Pro\ Max\ -\ 2025-12-03\ at\ 18.26.22\ -\ landscape.mov -vf scale=1920:886 -shortest -c:a aac output.mov`

Iphone app preview recordings must be less than 30 seconds.  They can be trimmed using the QuickTime Player.

### IPad

Requires 13" display.  Screen shots taken with ipad air 13"

Screen shots for store submission in ipad directory.

### MacOS

Screen Shots must be 1280x800 or other standard sizes.

Screen shots for store submission are in the macos directory.

## App previews

None yet

## Promotional Text

None yet
