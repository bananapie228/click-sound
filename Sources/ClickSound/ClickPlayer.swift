import AVFoundation

/// Plays key recordings with low latency. Call from the main thread.
final class ClickPlayer {
    var volume: Float = 0.5
    var pack: SoundPack

    private let engine = AVAudioEngine()
    private var nodes: [AVAudioPlayerNode] = []
    private var nextNode = 0
    private var idleTimer: DispatchWorkItem?

    init(pack: SoundPack) {
        self.pack = pack
        // Several nodes round-robin so fast typing doesn't cut off the previous click.
        for _ in 0..<8 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: SoundPack.format)
            nodes.append(node)
        }
    }

    func play(_ key: SoundKey, down: Bool) {
        guard let buffer = pack.sound(key, down: down) else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { NSLog("ClickSound: audio start failed: \(error)"); return }
            nodes.forEach { $0.play() }
        }
        let node = nodes[nextNode]
        nextNode = (nextNode + 1) % nodes.count
        node.volume = volume * .random(in: 0.85...1)
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)

        // A running audio engine keeps the Mac from idle-sleeping, so pause it once typing stops.
        idleTimer?.cancel()
        let pause = DispatchWorkItem { [weak self] in self?.engine.pause() }
        idleTimer = pause
        DispatchQueue.main.asyncAfter(deadline: .now() + 10, execute: pause)
    }
}
