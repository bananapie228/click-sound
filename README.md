# ClickSound

A tiny macOS menu bar app that makes your MacBook sound like a mechanical keyboard.
Every key you press plays a real switch recording through the speakers.

- 13 real switch recordings: soft (Topre, NK Cream, Alpaca), linear, tactile and clicky
- Separate press and release sounds, with dedicated recordings for Space, Enter and Backspace
- Low latency (native AVAudioEngine); a held key clicks once, like a real one
- Lives in the menu bar only, no Dock icon
- Listens to key events only to play a sound. Nothing is recorded or blocked

## Requirements

- macOS 13 or later
- Swift toolchain: Xcode or just the Command Line Tools (`xcode-select --install`)

## Build and run

```bash
git clone https://github.com/bananapie228/click-sound.git
cd click-sound
./setup-signing.sh   # once: creates a local code signing certificate
./build.sh
open ClickSound.app
```

`setup-signing.sh` adds a self-signed certificate named "ClickSound Local Signing" to your login keychain. It is only used to sign this app.
With a stable signature, macOS keeps the Accessibility permission when you rebuild. If macOS asks whether `codesign` may use the key, choose **Always Allow**.
You can skip this step. The app is then signed ad hoc, and macOS drops the permission after every rebuild.

## First launch

macOS asks for **Accessibility** access, which the app needs to see key presses in other apps.
Open **System Settings → Privacy & Security → Accessibility** and enable **ClickSound**.
The menu bar icon switches from ⚠ to ⌨ once access is granted, then start typing.
If it stays ⚠, choose **Quit** from its menu and open the app again.

macOS hides keystrokes in password fields from all apps, so there are no clicks there.

## Menu

- **Enabled**: turn the sound on or off
- **Sound ▸**: pick a switch. A preview plays on selection
- **Quiet / Medium / Loud**: volume
- **Key Release Sound**: also play a click when a key goes up
- **Quit**

## Start at login

Add `ClickSound.app` in **System Settings → General → Login Items → Open at Login**.

## Custom sounds

Add a folder `Sounds/<name>/` with `press/` and `release/` subfolders. Use these files:

- `GENERIC_R0.mp3` … `GENERIC_R4.mp3` in `press/`, and `GENERIC.mp3` in `release/`
- optionally `SPACE.mp3`, `ENTER.mp3` and `BACKSPACE.mp3` in both folders
- mono, 44.1 kHz

Then add a line to `SoundPack.all` in `Sources/ClickSound/SoundPack.swift` and rebuild.
To check that every pack loads:

```bash
./build.sh && ClickSound.app/Contents/MacOS/ClickSound --check
```

## Known issues

- Without `setup-signing.sh`, every rebuild silently drops the Accessibility permission and the icon shows ⚠. Run `setup-signing.sh` once to avoid that. For a build that already lost it, run `tccutil reset Accessibility local.clicksound`, relaunch, and grant access again.

## Credits

The switch recordings in `Sounds/` come from [kbsim](https://github.com/tplai/kbsim) by Thomas Lai, MIT License. See [`Sounds/LICENSE`](Sounds/LICENSE).

## License

[MIT](LICENSE)
