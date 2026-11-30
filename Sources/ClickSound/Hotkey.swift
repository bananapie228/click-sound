import Carbon.HIToolbox

/// A system-wide keyboard shortcut. Uses the Carbon hot key API: it needs no extra permission
/// and works in the App Sandbox.
enum Hotkey {
    private static var action: (() -> Void)?
    private static var ref: EventHotKeyRef?

    /// Registers ⌥⌘K. Returns false if another app already owns that shortcut.
    static func register(_ action: @escaping () -> Void) -> Bool {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            Hotkey.action?()
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x434C_4B53), id: 1)  // "CLKS"
        return RegisterEventHotKey(UInt32(kVK_ANSI_K), UInt32(optionKey | cmdKey), id,
                                   GetApplicationEventTarget(), 0, &ref) == noErr
    }
}
