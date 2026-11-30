// Renders the README demo video: text being typed with ClickSound's real switch recordings,
// in sync with an animated keycap. Nothing is screen-recorded; audio and frames come from the same timeline.
// Usage (from the repo root): swift scripts/make-demo.swift demo.mp4 [frames-dir]
import AppKit
import AVFoundation

let width = 1280, height = 720, fps = 30
let sampleRate = 44_100.0

// Deterministic randomness, so every render is identical.
var seed: UInt64 = 7
func random() -> Double {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return Double(seed >> 11) / Double(1 << 53)
}

// MARK: Script

struct Segment { let pack, name, detail, text: String }
let segments = [
    Segment(pack: "topre", name: "Topre", detail: "soft, muted", text: "Every key you press makes a sound."),
    Segment(pack: "cream", name: "NK Cream", detail: "soft linear", text: "Smooth and quiet for late nights."),
    Segment(pack: "mxblue", name: "Cherry MX Blue", detail: "clicky", text: "Or loud and clicky, if you prefer."),
    Segment(pack: "buckling", name: "Buckling Spring", detail: "vintage IBM", text: "Even a keyboard from 1985."),
]

struct Stroke { let down, up: Double; let key: String; let segment, chars: Int }
var strokes: [Stroke] = []
var segmentStart: [Double] = []
var clock = 0.0
for (i, segment) in segments.enumerated() {
    segmentStart.append(clock)
    clock += 0.7
    for (j, ch) in segment.text.enumerated() {
        strokes.append(Stroke(down: clock, up: clock + 0.07 + random() * 0.04,
                              key: ch == " " ? "SPACE" : "GENERIC", segment: i, chars: j + 1))
        clock += 0.06 + random() * 0.06 + (ch == " " ? 0.03 : 0) + (ch == "," ? 0.15 : 0)
    }
    clock += 0.2
    strokes.append(Stroke(down: clock, up: clock + 0.1, key: "ENTER", segment: i, chars: segment.text.count))
    clock += 1.0
}
let endCardStart = clock
let duration = clock + 3.2

// MARK: Audio

typealias Bank = [String: [[Float]]]

func load(_ dir: String) -> Bank {
    var bank: Bank = [:]
    for name in (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? [] where name.hasSuffix(".mp3") {
        let base = String(name.dropLast(4))
        let key = base.hasPrefix("GENERIC_R") ? "GENERIC" : base
        guard ["GENERIC", "SPACE", "ENTER", "BACKSPACE"].contains(key),
              let file = try? AVAudioFile(forReading: URL(fileURLWithPath: "\(dir)/\(name)")),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil
        else { continue }
        bank[key, default: []].append(Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength))))
    }
    return bank
}

var mix = [Float](repeating: 0, count: Int(duration * sampleRate))
for (i, segment) in segments.enumerated() {
    var press = load("Sounds/\(segment.pack)/press"), release = load("Sounds/\(segment.pack)/release")
    precondition(press["GENERIC"] != nil && release["GENERIC"] != nil, "missing recordings for \(segment.pack)")
    // Same per-pack loudness matching as the app.
    let peak = (press.values.flatMap { $0 } + release.values.flatMap { $0 }).flatMap { $0 }.map(abs).max()!
    press = press.mapValues { $0.map { $0.map { $0 * 0.9 / peak } } }
    release = release.mapValues { $0.map { $0.map { $0 * 0.9 / peak } } }

    func add(_ bank: Bank, _ key: String, at time: Double) {
        let options = bank[key] ?? bank["GENERIC"]!
        let sample = options[Int(random() * Double(options.count))]
        let gain = Float(0.75 + random() * 0.15)
        let start = Int(time * sampleRate)
        for (k, v) in sample.enumerated() where start + k < mix.count { mix[start + k] += v * gain }
    }
    for stroke in strokes where stroke.segment == i {
        add(press, stroke.key, at: stroke.down)
        add(release, stroke.key, at: stroke.up)
    }
}
let mixPeak = mix.map(abs).max()!
if mixPeak > 0.95 { mix = mix.map { $0 * 0.95 / mixPeak } }

// MARK: Drawing

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func rounded(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    return NSFont(descriptor: base.fontDescriptor.withDesign(.rounded)!, size: size)!
}

func text(_ string: String, _ font: NSFont, _ fill: NSColor, in rect: CGRect, align: NSTextAlignment = .left, alpha: CGFloat = 1) {
    let style = NSMutableParagraphStyle()
    style.alignment = align
    NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: fill.withAlphaComponent(fill.alphaComponent * alpha),
                                                    .paragraphStyle: style])
        .draw(with: rect, options: [.usesLineFragmentOrigin])
}

func roundedRect(_ ctx: CGContext, _ rect: CGRect, _ radius: CGFloat) {
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
}

func gradient(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, top: NSColor, bottom: NSColor) {
    ctx.saveGState()
    roundedRect(ctx, rect, radius)
    ctx.clip()
    let g = CGGradient(colorsSpace: nil, colors: [top.cgColor, bottom.cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [])
    ctx.restoreGState()
}

/// The app icon's keycap. `press` 0…1 pushes it down; `scale` resizes around `center`.
func keycap(_ ctx: CGContext, center: CGPoint, scale: CGFloat, press: CGFloat) {
    let w = 300 * scale, h = 285 * scale
    let body = CGRect(x: center.x - w / 2, y: center.y - h / 2 - 12 * scale * press, width: w, height: h)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: (-20 + 12 * press) * scale), blur: (34 - 18 * press) * scale,
                  color: color(0x05081C, 0.65).cgColor)
    roundedRect(ctx, body, 60 * scale)
    ctx.setFillColor(color(0xD9CDB5).cgColor)
    ctx.fillPath()
    ctx.restoreGState()
    gradient(ctx, body, radius: 60 * scale, top: color(0xE6DCC8), bottom: color(0xC2B394))
    let face = CGRect(x: body.minX + 36 * scale, y: body.minY + 72 * scale, width: w - 72 * scale, height: h - 92 * scale)
    gradient(ctx, face, radius: 42 * scale, top: color(0xFFFBF2).blended(withFraction: 0.08 * press, of: .black)!,
             bottom: color(0xEFE6D4).blended(withFraction: 0.08 * press, of: .black)!)
}

let keycapCenter = CGPoint(x: 360, y: 372)

func pressAmount(at t: Double) -> CGFloat {
    strokes.map { s -> Double in
        if t < s.down { return 0 }
        if t < s.down + 0.025 { return (t - s.down) / 0.025 }
        if t < s.up { return 1 }
        return max(0, 1 - (t - s.up) / 0.06)
    }.max().map { CGFloat($0) } ?? 0
}

func fade(_ t: Double, from start: Double, to end: Double, edge: Double = 0.3) -> CGFloat {
    CGFloat(max(0, min(1, (t - start) / edge, (end - t) / edge)))
}

func drawFrame(_ ctx: CGContext, at t: Double) {
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    let full = CGRect(x: 0, y: 0, width: width, height: height)
    gradient(ctx, full, radius: 0, top: color(0x2B3A8C), bottom: color(0x121738))

    let ending = CGFloat(max(0, min(1, (t - endCardStart) / 0.5)))
    let scene = 1 - ending

    if scene > 0 {
        ctx.saveGState()
        ctx.setAlpha(scene)
        // Sound: the keycap outline echoing outward from each keystroke.
        for s in strokes where t >= s.down && t - s.down < 0.45 {
            let age = (t - s.down) / 0.45
            let grow = 20 + CGFloat(age) * 150
            let heavy = s.key != "GENERIC"
            let r = CGRect(x: keycapCenter.x - 150 - grow, y: keycapCenter.y - 142 - grow, width: 300 + 2 * grow, height: 285 + 2 * grow)
            roundedRect(ctx, r, 60 + grow * 0.6)
            ctx.setStrokeColor(color(0x9DB0FF, CGFloat(pow(1 - age, 2)) * (heavy ? 0.7 : 0.4)).cgColor)
            ctx.setLineWidth(heavy ? 7 : 4)
            ctx.strokePath()
        }
        keycap(ctx, center: keycapCenter, scale: 1, press: pressAmount(at: t))

        // Current switch and the text typed so far.
        let index = segmentStart.lastIndex { $0 <= t } ?? 0
        let end = index + 1 < segments.count ? segmentStart[index + 1] : endCardStart + 0.5
        let alpha = fade(t, from: segmentStart[index], to: end)
        let segment = segments[index]
        text(segment.name, rounded(54, .bold), color(0xFFF6E6), in: CGRect(x: 660, y: 452, width: 580, height: 72), alpha: alpha)
        text(segment.detail, rounded(26, .medium), color(0x9DB0FF), in: CGRect(x: 662, y: 412, width: 580, height: 40), alpha: alpha)

        let typed = strokes.filter { $0.segment == index && $0.down <= t }.map(\.chars).max() ?? 0
        let lastKey = strokes.filter { $0.segment == index && $0.down <= t }.last?.down ?? -1
        let caretOn = t - lastKey < 0.5 || Int(t * 2.2) % 2 == 0
        let body = NSMutableAttributedString(string: String(segment.text.prefix(typed)),
                                             attributes: [.font: rounded(36, .regular), .foregroundColor: NSColor.white.withAlphaComponent(0.94 * alpha)])
        body.append(NSAttributedString(string: "|", attributes: [.font: rounded(36, .light),
                                                                .foregroundColor: color(0x9DB0FF, caretOn ? alpha : 0)]))
        body.draw(with: CGRect(x: 662, y: 230, width: 540, height: 160), options: [.usesLineFragmentOrigin])
        ctx.restoreGState()
    }

    if ending > 0 {
        ctx.saveGState()
        ctx.setAlpha(ending * CGFloat(min(1, (duration - t) / 0.4)))
        keycap(ctx, center: CGPoint(x: 640, y: 470), scale: 0.42, press: 0)
        text("ClickSound", rounded(68, .bold), color(0xFFF6E6), in: CGRect(x: 0, y: 300, width: width, height: 90), align: .center)
        text("Your MacBook, but it sounds like a mechanical keyboard.", rounded(26, .medium), color(0x9DB0FF),
             in: CGRect(x: 0, y: 256, width: width, height: 40), align: .center)
        text("github.com/bananapie228/click-sound", rounded(22, .regular), color(0xFFF6E6, 0.8),
             in: CGRect(x: 0, y: 196, width: width, height: 34), align: .center)
        ctx.restoreGState()
    }
}

// MARK: Output

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let temp = FileManager.default.temporaryDirectory.appendingPathComponent("clicksound-demo-\(getpid())")
try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: temp) }

func makeContext() -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
              space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
}

// Optional preview stills, for checking the look without watching the video.
if CommandLine.arguments.count > 2 {
    let dir = CommandLine.arguments[2]
    try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for (name, t) in [("1-topre", strokes[20].down + 0.03), ("2-cream", segmentStart[1] + 2.0),
                      ("3-mxblue", segmentStart[2] + 2.6), ("4-end", duration - 1)] {
        let ctx = makeContext()
        drawFrame(ctx, at: t)
        let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }
}

// Audio track.
let audioURL = temp.appendingPathComponent("audio.m4a")
let audioFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
do {
    let buffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: AVAudioFrameCount(mix.count))!
    buffer.frameLength = buffer.frameCapacity
    mix.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: mix.count) }
    // AAC at a generous bit rate: clicks are sharp transients that low bit rates smear.
    let aac: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sampleRate,
                              AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 160_000]
    try AVAudioFile(forWriting: audioURL, settings: aac, commonFormat: .pcmFormatFloat32, interleaved: false).write(from: buffer)
}

// Video track.
let videoURL = temp.appendingPathComponent("video.mov")
let writer = try AVAssetWriter(outputURL: videoURL, fileType: .mov)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)
for frame in 0..<Int(duration * Double(fps)) {
    while !input.isReadyForMoreMediaData { usleep(1000) }
    var pixelBuffer: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pixelBuffer)
    let pb = pixelBuffer!
    CVPixelBufferLockBaseAddress(pb, [])
    let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb), width: width, height: height, bitsPerComponent: 8,
                        bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    drawFrame(ctx, at: Double(frame) / Double(fps))
    CVPixelBufferUnlockBaseAddress(pb, [])
    adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps)))
}
input.markAsFinished()
let written = DispatchSemaphore(value: 0)
writer.finishWriting { written.signal() }
written.wait()
precondition(writer.status == .completed, "video failed: \(String(describing: writer.error))")

// Mux both tracks into an .mp4 without re-encoding.
let composition = AVMutableComposition()
let videoAsset = AVURLAsset(url: videoURL), audioAsset = AVURLAsset(url: audioURL)
let range = CMTimeRange(start: .zero, duration: CMTime(seconds: duration, preferredTimescale: 600))
try composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
    .insertTimeRange(range, of: videoAsset.tracks(withMediaType: .video)[0], at: .zero)
try composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)!
    .insertTimeRange(range, of: audioAsset.tracks(withMediaType: .audio)[0], at: .zero)
try? FileManager.default.removeItem(at: output)
let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough)!
exporter.outputURL = output
exporter.outputFileType = .mp4
let exported = DispatchSemaphore(value: 0)
exporter.exportAsynchronously { exported.signal() }
exported.wait()
precondition(exporter.status == .completed, "export failed: \(String(describing: exporter.error))")
print("Wrote \(output.path) (\(String(format: "%.1f", duration)) s)")
