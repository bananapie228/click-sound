import CoreGraphics

/// Listens to key presses in all apps through a listen-only event tap.
/// Needs only the Input Monitoring permission: the tap can't change, block or inject events.
enum KeyMonitor {
    typealias Handler = (_ keyCode: UInt16, _ isDown: Bool) -> Void

    static func hasAccess(prompt: Bool) -> Bool {
        prompt ? CGRequestListenEventAccess() : CGPreflightListenEventAccess()
    }

    // Modifier keys only send flagsChanged; the flag being set tells press vs release.
    private static let modifierFlag: [Int64: CGEventFlags] = [
        56: .maskShift, 60: .maskShift, 59: .maskControl, 62: .maskControl, 58: .maskAlternate, 61: .maskAlternate,
        55: .maskCommand, 54: .maskCommand, 57: .maskAlphaShift, 63: .maskSecondaryFn,
    ]

    private static var handler: Handler?
    private static var tap: CFMachPort?

    /// Returns false if macOS refused the tap (no Input Monitoring access yet).
    static func start(_ handler: @escaping Handler) -> Bool {
        let mask = [CGEventType.keyDown, .keyUp, .flagsChanged].reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
                                          eventsOfInterest: mask, callback: callback, userInfo: nil)
        else { return false }
        self.handler = handler
        self.tap = tap
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        return true
    }

    private static let callback: CGEventTapCallBack = { _, type, event, _ in
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        switch type {
        case .keyDown where event.getIntegerValueField(.keyboardEventAutorepeat) == 0:
            handler?(UInt16(code), true)  // held key clicks once, like a real one
        case .keyUp:
            handler?(UInt16(code), false)
        case .flagsChanged:
            if let flag = modifierFlag[code] { handler?(UInt16(code), event.flags.contains(flag)) }
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        default:
            break
        }
        return Unmanaged.passUnretained(event)
    }
}
