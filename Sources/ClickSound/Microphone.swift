import CoreAudio
import Foundation

/// Whether any app is recording from a microphone right now (a call, dictation, a voice memo).
/// Reads only Core Audio's per-app "is capturing" flag; ClickSound never opens the microphone itself.
enum Microphone {
    private static var cached = (value: false, at: Date.distantPast)

    /// The answer is cached for a second: asking Core Audio costs about 1 ms, too much for every keystroke.
    static func isInUseCached() -> Bool {
        if Date().timeIntervalSince(cached.at) > 1 { cached = (isInUse(), Date()) }
        return cached.value
    }

    static func isInUse() -> Bool {
        // shortcut: the per-app flag exists only on macOS 14.2+, so this auto-mute is off on older systems.
        guard #available(macOS 14.2, *) else { return false }
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyProcessObjectList,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return false }
        var processes = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &processes) == noErr else { return false }

        address.mSelector = kAudioProcessPropertyIsRunningInput
        return processes.contains { process in
            var running: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            return AudioObjectGetPropertyData(process, &address, 0, nil, &size, &running) == noErr && running != 0
        }
    }
}
