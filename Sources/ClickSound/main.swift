import AppKit

// `ClickSound --check`: self-check that every bundled pack loads.
if CommandLine.arguments.dropFirst().first == "--check" {
    for (id, _) in SoundPack.all {
        let pack = SoundPack.named(id)
        print(id, "press:", pack.press.mapValues(\.count), "release:", pack.release.mapValues(\.count))
        precondition(pack.id == id && pack.sound(.generic, down: true) != nil && pack.sound(.generic, down: false) != nil,
                     "\(id): missing recordings")
    }
    exit(0)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let player = ClickPlayer(pack: .named(UserDefaults.standard.string(forKey: "profile")))
    private let defaults = UserDefaults.standard
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var listening = false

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
        defaults.register(defaults: ["enabled": true, "volume": 0.5, "releaseSound": true])
        statusItem.menu = menu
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
        player.play(SoundKey(keyCode: code), down: down)
    }

    private func refresh() {
        let enabled = defaults.bool(forKey: "enabled"), volume = defaults.float(forKey: "volume")
        player.volume = volume
        statusItem.button?.appearsDisabled = !enabled
        // Warning icon while macOS hasn't granted access, so a silent app is visibly not working.
        statusItem.button?.image = listening ? Self.keycapIcon
            : NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "ClickSound")

        menu.removeAllItems()
        if !listening { add("⚠︎ Grant Input Monitoring Access…", #selector(openAccessSettings)) }
        add("Enabled", #selector(toggleEnabled), on: enabled)
        menu.addItem(.separator())
        let sounds = NSMenu()
        for (id, title) in SoundPack.all {
            add(title, #selector(setProfile(_:)), on: id == player.pack.id, to: sounds).representedObject = id
        }
        let current = SoundPack.all.first { $0.id == player.pack.id }!.title
        menu.addItem(withTitle: "Sound: \(current)", action: nil, keyEquivalent: "").submenu = sounds
        menu.addItem(.separator())
        for (title, level) in [("Quiet", 0.25), ("Medium", 0.5), ("Loud", 1.0)] as [(String, Float)] {
            add(title, #selector(setVolume(_:)), on: volume == level).representedObject = level
        }
        menu.addItem(.separator())
        add("Key Release Sound", #selector(toggleRelease), on: defaults.bool(forKey: "releaseSound"))
        menu.addItem(.separator())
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
    }

    @objc private func toggleRelease() {
        defaults.set(!defaults.bool(forKey: "releaseSound"), forKey: "releaseSound")
        refresh()
    }

    @objc private func setVolume(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as! Float, forKey: "volume")
        refresh()
        player.play(.generic, down: true)  // preview the new level
    }

    @objc private func setProfile(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as! String, forKey: "profile")
        player.pack = .named(sender.representedObject as? String)
        refresh()
        player.play(.generic, down: true)  // preview the new sound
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
