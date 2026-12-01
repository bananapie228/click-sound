# ClickSound

A tiny macOS menu bar app that makes your MacBook sound like a mechanical keyboard.
Every key you press plays a real switch recording through the speakers.

https://github.com/user-attachments/assets/f5ab4b0a-95d8-401e-92f2-8024797f2e93

<sub>Turn the sound on</sub>

- 13 real switch recordings: soft (Topre, NK Cream, Alpaca), linear, tactile and clicky
- Separate press and release sounds, with dedicated recordings for Space, Enter and Backspace
- Low latency (native AVAudioEngine); a held key clicks once, like a real one
- Lives in the menu bar only, no Dock icon
- Privacy first: listen-only key access, App Sandbox with no network. See [Privacy & Security](#privacy--security)

## Download

Requires macOS 13 or later, on Apple Silicon or Intel.

1. Download `ClickSound.zip` from the [latest release](https://github.com/bananapie228/click-sound/releases/latest) and unzip it.
2. Move **ClickSound** to your **Applications** folder.
3. Open it. macOS warns that it can't verify the developer, because ClickSound is free and isn't notarized by Apple.
   Click **Done**, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to ClickSound.
   You only need to do this once.
4. Grant **Input Monitoring** access (see [First launch](#first-launch)).

Releases are signed with the project's self-signed certificate, so macOS keeps the Input Monitoring permission when you update.
To check that your copy is the official build, run:

```bash
codesign -d -r- /Applications/ClickSound.app
```

The output should end with `certificate leaf = H"e5e6104e6da8f5fa7f8c2544db98bcf87a4e2f6f"`.
If it doesn't, the app wasn't built by this project: delete it.

## First launch

macOS asks for **Input Monitoring** access, which the app needs to hear key presses in other apps.
Open **System Settings → Privacy & Security → Input Monitoring** and enable **ClickSound**.
The menu bar icon switches from ⚠ to a keycap once access is granted, then start typing.
If it stays ⚠, choose **Quit** from its menu (or accept macOS's "Quit & Reopen") and open the app again.

macOS hides keystrokes in password fields from all apps, so there are no clicks there.

## Menu

Click the keycap icon in the menu bar. It's a monochrome outline of the app icon's keycap, and macOS tints it to match light and dark menu bars.
It dims while the sound is off and turns into ⚠ when the app has no Input Monitoring access.

- **Enabled** (**⌥⌘K** from anywhere): turn the sound on or off
- **Mute in _app_**: silence clicks in the app you were just using, for example a game or a video call app
- **Muted Apps ▸**: apps you've muted. Choose one to unmute it
- **Mute While Microphone Is in Use** (on by default): no clicks while any app records from a microphone, so people on a call don't hear them. ClickSound only checks whether the microphone is busy and never opens it. Needs macOS 14.2 or later
- **Sound ▸**: pick a switch. A preview plays on selection
- **Volume**: slider. A preview plays when you release it
- **Key Release Sound**: also play a click when a key goes up
- **Open at Login**: start ClickSound when you log in
- **Check for Updates…**: opens the releases page in your browser. The app itself never goes online
- **Quit**

## Build from source

Requires macOS 13 or later and a Swift toolchain: Xcode or just the Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/bananapie228/click-sound.git
cd click-sound
./setup-signing.sh   # once: creates a local code signing certificate
./build.sh
open ClickSound.app
```

`setup-signing.sh` creates a local certificate, so macOS keeps the Input Monitoring permission across rebuilds.
Each build asks for your keychain password: click **Allow**, not **Always Allow** ([why](#privacy--security)).

### Adding a switch sound

The app has no setting for custom sounds: new switches are added in the source code and ship with the next build.

1. Add a folder `Sounds/<name>/` with `press/` and `release/` subfolders:
   - `GENERIC_R0.mp3` … `GENERIC_R4.mp3` in `press/`, and `GENERIC.mp3` in `release/`
   - optionally `SPACE.mp3`, `ENTER.mp3` and `BACKSPACE.mp3` in both folders
   - mono, 44.1 kHz
2. Add a line to `SoundPack.all` in `Sources/ClickSound/SoundPack.swift`.
3. Rebuild and check that every pack loads:

   ```bash
   ./build.sh && ClickSound.app/Contents/MacOS/ClickSound --check
   ```

To contribute a sound, open a pull request. Only send recordings you made yourself or that are licensed for redistribution (for example CC0), and say where they come from.

## Known issues

- Without `setup-signing.sh`, every rebuild silently drops the Input Monitoring permission and the icon shows ⚠. Run `setup-signing.sh` once to avoid that. For a build that already lost it, run `tccutil reset ListenEvent local.clicksound`, relaunch, and grant access again.

## Privacy & Security

An app that can hear your keyboard deserves suspicion, so here is exactly what ClickSound can and can't do.

- **Listen-only access.** Keys arrive through a listen-only event tap, which needs only the **Input Monitoring** permission. It can't block, change or type keys, and it can't control other apps. Accessibility access is not needed.
- **Only the key code is used.** The app reads which key was pressed (to choose Space/Enter/Backspace sounds) and whether it went down or up. It never reads the typed characters, never logs keys and never writes them anywhere.
- **No network, enforced by macOS.** The app runs in the App Sandbox with no entitlements besides the sandbox itself (`ClickSound.entitlements`). macOS blocks every network connection and all access to your files, so even a bug couldn't send keystrokes anywhere.
- **Password fields are invisible to it.** macOS turns on Secure Input in password fields and stops delivering those keystrokes to every app.
- **Small, auditable code.** A few hundred lines of Swift in `Sources/`, plus the audio files in `Sounds/`. Read it before you build.
- **Signing key.** macOS ties the permission to the app's signing certificate. Anyone who can use your "ClickSound Local Signing" key could sign another program as ClickSound and inherit its Input Monitoring access. That is why the key asks for your keychain password every time. Keep clicking **Allow**, not **Always Allow**. To remove it, delete "ClickSound Local Signing" in Keychain Access.
- **Not notarized by Apple.** Release builds are signed with the project's self-signed certificate, not an Apple Developer ID, so macOS asks you to approve the first launch. Download only from this repository's Releases page and check the certificate as shown in [Download](#download), or build from source yourself.

Found a security problem? Please [report it privately](https://github.com/bananapie228/click-sound/security/advisories/new), not in a public issue. See [SECURITY.md](SECURITY.md).

## Credits

The switch recordings in `Sounds/` come from [kbsim](https://github.com/tplai/kbsim) by Thomas Lai, MIT License. See [`Sounds/LICENSE`](Sounds/LICENSE).

## License

[MIT](LICENSE)
