import AppKit

/// Listens (read-only) to key presses in all apps. Needs the Accessibility permission.
enum KeyMonitor {
    static func hasAccess(prompt: Bool) -> Bool {
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary)
    }

    // Modifier keys only send flagsChanged; the flag being set tells press vs release.
    private static let modifierFlag: [UInt16: NSEvent.ModifierFlags] = [
        56: .shift, 60: .shift, 59: .control, 62: .control, 58: .option, 61: .option,
        55: .command, 54: .command, 57: .capsLock, 63: .function,
    ]

    static func start(_ handler: @escaping (_ keyCode: UInt16, _ isDown: Bool) -> Void) -> Any? {
        NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { e in
            switch e.type {
            case .keyDown where !e.isARepeat: handler(e.keyCode, true)  // held key clicks once, like a real one
            case .keyUp: handler(e.keyCode, false)
            case .flagsChanged:
                if let flag = modifierFlag[e.keyCode] { handler(e.keyCode, e.modifierFlags.contains(flag)) }
            default: break
            }
        }
    }
}
