import AVFoundation

/// Which recording a key uses; a pack falls back to `.generic` when it has no special one.
enum SoundKey: String {
    case generic = "GENERIC", space = "SPACE", enter = "ENTER", backspace = "BACKSPACE"

    init(keyCode: UInt16) {
        switch keyCode {
        case 49: self = .space
        case 36, 76: self = .enter
        case 51: self = .backspace
        default: self = .generic
        }
    }
}

/// Real switch recordings from Contents/Resources/Sounds/<id>/{press,release}/*.mp3 (taken from github.com/tplai/kbsim).
final class SoundPack {
    static let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    static let all: [(id: String, title: String)] = [
        ("topre", "Topre — soft, muted"),
        ("cream", "NK Cream — soft linear"),
        ("alpaca", "Alpaca — soft linear"),
        ("mxblack", "Cherry MX Black — linear"),
        ("redink", "Gateron Red Ink — linear"),
        ("blackink", "Gateron Black Ink — linear"),
        ("turquoise", "Tealios — linear"),
        ("holypanda", "Holy Panda — tactile"),
        ("mxbrown", "Cherry MX Brown — tactile"),
        ("mxblue", "Cherry MX Blue — clicky"),
        ("boxnavy", "Kailh Box Navy — clicky, loud"),
        ("bluealps", "Alps Blue — clicky"),
        ("buckling", "Buckling Spring — vintage IBM"),
    ]

    static func named(_ id: String?) -> SoundPack { SoundPack(id: all.first { $0.id == id }?.id ?? all[0].id) }

    let id: String
    let press: [SoundKey: [AVAudioPCMBuffer]]
    let release: [SoundKey: [AVAudioPCMBuffer]]

    private init(id: String) {
        self.id = id
        let dir = Bundle.main.resourceURL!.appendingPathComponent("Sounds/\(id)")
        press = Self.load(dir.appendingPathComponent("press"))
        release = Self.load(dir.appendingPathComponent("release"))

        // Recordings differ in loudness between switches: bring each pack to the same peak level.
        let buffers: [AVAudioPCMBuffer] = press.values.flatMap { $0 } + release.values.flatMap { $0 }
        var peak: Float = 0
        for b in buffers {
            for i in 0..<Int(b.frameLength) { peak = max(peak, abs(b.floatChannelData![0][i])) }
        }
        guard peak > 0 else { return }
        for b in buffers {
            for i in 0..<Int(b.frameLength) { b.floatChannelData![0][i] *= 0.9 / peak }
        }
    }

    func sound(_ key: SoundKey, down: Bool) -> AVAudioPCMBuffer? {
        let bank = down ? press : release
        return (bank[key] ?? bank[.generic])?.randomElement()
    }

    private static func load(_ dir: URL) -> [SoundKey: [AVAudioPCMBuffer]] {
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        var bank: [SoundKey: [AVAudioPCMBuffer]] = [:]
        for url in files where url.pathExtension == "mp3" {
            let name = url.deletingPathExtension().lastPathComponent
            // GENERIC_R0…R4 are variants of a regular key; extras like GENERIC_long are skipped.
            guard let key = SoundKey(rawValue: name.hasPrefix("GENERIC_R") ? "GENERIC" : name),
                  let file = try? AVAudioFile(forReading: url), file.processingFormat == format,
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)),
                  (try? file.read(into: buffer)) != nil
            else { continue }
            bank[key, default: []].append(buffer)
        }
        return bank
    }
}
