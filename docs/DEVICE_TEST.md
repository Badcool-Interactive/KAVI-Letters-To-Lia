# KAVI device test (release candidate)

Play the **normal (release) build** on each device. Note anything odd with the device name, and a photo or screenshot if you can. Each device needs about 15 minutes. Tick a line only after you have seen it yourself.

## Every device
- [ ] It starts and reaches the title within about 10 s. The intro plays once.
- [ ] One Story chapter, one Endless run, and one Daily Relay run up to the first tower.
- [ ] Switching away mid-run **pauses** the game, and Resume carries on:
  - PC: Alt-Tab;
  - phone: pull down the notification shade, or press Home;
  - browser: switch tabs.
- [ ] A repair panel works with this device's input (mouse, touch drag, or controller).
- [ ] Settings › Language: try Ελληνικά, Български and Română. Look for text that overflows its box, empty squares instead of letters, or English left behind. Then set it back.
- [ ] Sound plays: music, effects and world sounds.
- [ ] Quit, start again: the best scores, Stamps and Garage items are still there.

## Windows PC (`Kavi.exe`)
- [ ] Windows SmartScreen may say "Windows protected your PC" (the game isn't code-signed yet). Click **More info → Run anyway** and note that you had to.
- [ ] Fullscreen: Settings › Graphics › Fullscreen, F11, and Alt+Enter. The choice is remembered after a restart.
- [ ] A controller (Xbox or PlayStation): the menus and a run.

## Handheld (Steam Deck or similar, Linux build)
- [ ] The game opens fullscreen or can be switched to it; the text is readable at arm's length.
- [ ] Controls work without a keyboard.

## A cheap Android phone (debug APK)
- [ ] Install it next to the store version, or uninstall the old one first: a debug APK can't update a release build.
- [ ] The frame rate feels smooth; Settings › Graphics › Performance overlay › Simple shows the fps.
- [ ] Touch: the buttons are big enough, and the repair cables can be dragged.
- [ ] The notification shade and the Home button pause the game, and Back opens the pause menu.

## iPhone, in the browser
- Use the https page (the itch.io draft page, or GitHub Pages after release). A plain `http://` address on the home network can block sound in Safari.
- [ ] Tap to start; sound plays after the first tap.
- [ ] Landscape works, and the touch buttons don't cover anything important.
- [ ] Switching to another app and back pauses the game.

## Report
Write the results in the release pull request: one line per device, with "OK" or what went wrong.
