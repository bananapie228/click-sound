import AppKit
import ServiceManagement

// `ClickSound --check`: self-check that every bundled pack loads.
if CommandLine.arguments.dropFirst().first == "--check" {
    for (id, _) in SoundPack.all {
        let pack = SoundPack.named(id)
        print(id, "press:", pack.press.mapValues(\.count), "release:", pack.release.mapValues(\.count))
        precondition(pack.id == id && pack.sound(.generic, down: true) != nil && pack.sound(.generic, down: false) != nil,
                     "\(id): missing recordings")
    }
    print("microphone in use:", Microphone.isInUse())
    exit(0)
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let player = ClickPlayer(pack: .named(UserDefaults.standard.string(forKey: "profile")))
    private let defaults = UserDefaults.standard
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var listening = false
    private var hotkeyRegistered = false

    /// The app icon's keycap as a monochrome template image, so macOS tints it for light and dark menu bars.
    private static let keycapIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let body = NSBezierPath(roundedRect: NSRect(x: 1.75, y: 2.25, width: 14.5, height: 13.5), xRadius: 3.5, yRadius: 3.5)
            body.lineWidth = 1.5
            body.stroke()
            // Top face sits higher than center, like the keycap in the app icon.
            let face = NSBezierPath(roundedRect: NSRect(x: 4.25, y: 6.25, width: 9.5, height: 7), xRadius: 2, yRadius: 2)
            face.lineWidth = 1.25
            face.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "ClickSound"
        return image
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["enabled": true, "volume": 0.5, "releaseSound": true, "muteWhileMicInUse": true])
        menu.delegate = self
        statusItem.menu = menu
        hotkeyRegistered = Hotkey.register { [weak self] in self?.toggleEnabled() }
        refresh()

        if KeyMonitor.hasAccess(prompt: true), startListening() { return }
        // Start as soon as the user grants access.
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard let self, KeyMonitor.hasAccess(prompt: false), self.startListening() else { return }
            timer.invalidate()
        }
    }

    private func startListening() -> Bool {
        listening = KeyMonitor.start { [weak self] code, down in self?.key(code, down: down) }
        refresh()
        return listening
    }

    private func key(_ code: UInt16, down: Bool) {
        guard defaults.bool(forKey: "enabled"), down || defaults.bool(forKey: "releaseSound") else { return }
        if let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, mutedApps.contains(app) { return }
        if defaults.bool(forKey: "muteWhileMicInUse"), Microphone.isInUseCached() { return }
        player.play(SoundKey(keyCode: code), down: down)
    }

    private var mutedApps: [String] {
        get { defaults.stringArray(forKey: "mutedApps") ?? [] }
        set { defaults.set(newValue, forKey: "mutedApps") }
    }

    private func appName(_ bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path)
    }

    // Rebuild on every open, so "Mute in <app>" names the app you were just using.
    func menuNeedsUpdate(_ menu: NSMenu) { refresh() }

    private func refresh() {
        let enabled = defaults.bool(forKey: "enabled"), volume = defaults.float(forKey: "volume")
        player.volume = volume
        statusItem.button?.appearsDisabled = !enabled
        // Warning icon while macOS hasn't granted access, so a silent app is visibly not working.
        statusItem.button?.image = listening ? Self.keycapIcon
            : NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "ClickSound")

        menu.removeAllItems()
        if !listening { add("⚠︎ Grant Input Monitoring Access…", #selector(openAccessSettings)) }
        let enabledItem = add("Enabled", #selector(toggleEnabled), on: enabled)
        if hotkeyRegistered {
            enabledItem.keyEquivalent = "k"
            enabledItem.keyEquivalentModifierMask = [.option, .command]
        }

        if let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, app != Bundle.main.bundleIdentifier {
            add("Mute in \(appName(app))", #selector(toggleMutedApp(_:)), on: mutedApps.contains(app)).representedObject = app
        }
        if !mutedApps.isEmpty {
            let muted = NSMenu()
            for app in mutedApps {
                add(appName(app), #selector(toggleMutedApp(_:)), on: true, to: muted).representedObject = app
            }
            menu.addItem(withTitle: "Muted Apps", action: nil, keyEquivalent: "").submenu = muted
        }
        add("Mute While Microphone Is in Use", #selector(toggleMicMute), on: defaults.bool(forKey: "muteWhileMicInUse"))
        menu.addItem(.separator())

        let sounds = NSMenu()
        for (id, title) in SoundPack.all {
            add(title, #selector(setProfile(_:)), on: id == player.pack.id, to: sounds).representedObject = id
        }
        let current = SoundPack.all.first { $0.id == player.pack.id }!.title
        menu.addItem(withTitle: "Sound: \(current)", action: nil, keyEquivalent: "").submenu = sounds
        menu.addItem(withTitle: "Volume", action: nil, keyEquivalent: "").isEnabled = false
        let slider = NSSlider(value: Double(volume), minValue: 0, maxValue: 1, target: self, action: #selector(setVolume(_:)))
        slider.isContinuous = true  // save while dragging: a release outside the menu must not lose the last value
        slider.setAccessibilityLabel("Volume")
        // Stretch with the menu; the left edge lines up with the item titles.
        let row = NSView(frame: NSRect(x: 0, y: 0, width: 240, height: 28))
        row.autoresizingMask = [.width]
        slider.frame = NSRect(x: 26, y: 2, width: 240 - 26 - 14, height: 24)
        slider.autoresizingMask = [.width]
        row.addSubview(slider)
        let sliderItem = NSMenuItem()
        sliderItem.view = row
        menu.addItem(sliderItem)
        add("Key Release Sound", #selector(toggleRelease), on: defaults.bool(forKey: "releaseSound"))
        menu.addItem(.separator())

        add("Open at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add("Check for Updates…", #selector(checkForUpdates))
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        menu.addItem(withTitle: "ClickSound \(version)", action: nil, keyEquivalent: "").isEnabled = false
        add("Quit", #selector(NSApplication.terminate(_:)), target: NSApp).keyEquivalent = "q"
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, on: Bool = false, target: AnyObject? = nil,
                     to menu: NSMenu? = nil) -> NSMenuItem {
        let item = (menu ?? self.menu).addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = target ?? self
        item.state = on ? .on : .off
        return item
    }

    @objc private func toggleEnabled() {
        defaults.set(!defaults.bool(forKey: "enabled"), forKey: "enabled")
        refresh()
        if defaults.bool(forKey: "enabled") { player.play(.generic, down: true) }  // audible "on"
    }

    @objc private func toggleMutedApp(_ sender: NSMenuItem) {
        let app = sender.representedObject as! String
        mutedApps = mutedApps.contains(app) ? mutedApps.filter { $0 != app } : mutedApps + [app]
        refresh()
    }

    @objc private func toggleMicMute() {
        defaults.set(!defaults.bool(forKey: "muteWhileMicInUse"), forKey: "muteWhileMicInUse")
        refresh()
    }

    @objc private func toggleRelease() {
        defaults.set(!defaults.bool(forKey: "releaseSound"), forKey: "releaseSound")
        refresh()
    }

    @objc private func setVolume(_ sender: NSSlider) {
        let volume = sender.floatValue < 0.03 ? 0 : sender.floatValue  // the far left end is true silence
        defaults.set(volume, forKey: "volume")
        player.volume = volume
        if NSApp.currentEvent?.type == .leftMouseUp { player.play(.generic, down: true) }  // preview once, on release
    }

    @objc private func setProfile(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as! String, forKey: "profile")
        player.pack = .named(sender.representedObject as? String)
        refresh()
        player.play(.generic, down: true)  // preview the new sound
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            NSLog("ClickSound: login item change failed: \(error)")
            SMAppService.openSystemSettingsLoginItems()  // let the user approve or fix it there
        }
        refresh()
    }

    @objc private func checkForUpdates() {
        NSWorkspace.shared.open(URL(string: "https://github.com/bananapie228/click-sound/releases/latest")!)
    }

    @objc private func openAccessSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)  // menu bar only, also when run outside the .app bundle
app.run()
