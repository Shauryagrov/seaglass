import AVFoundation
import os

struct Slice: Codable { let start: Int; let count: Int }
struct Pack { let samples: UnsafeMutablePointer<Float>; let down: [Slice]; let up: [Slice] }

/// A fixed pool of voices mixed straight in the render callback, so a key never waits on a player node.
final class Mixer {
    private struct Voice {
        var data: UnsafeMutablePointer<Float>?
        var pos = 0.0, end = 0.0, rate = 1.0
        var l: Float = 0, r: Float = 0
    }
    static let rate = 48_000.0
    private let voices = UnsafeMutablePointer<Voice>.allocate(capacity: 32)
    private let lock = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)
    private let shared = UnsafeMutablePointer<Float>.allocate(capacity: 4) // volume, tone, lpL, lpR
    private var next = 0
    private(set) var packs: [String: Pack] = [:]
    private var held: [Int: Int] = [:]
    private var last = -1
    private var idle: DispatchWorkItem?
    private let queue = DispatchQueue(label: "seaglass.audio", qos: .userInteractive)
    let engine = AVAudioEngine()
    private let room = AVAudioUnitReverb()

    var pack = "driftwood"
    var spread: Float = 0.5
    var releases = true
    func set(volume: Float, tone: Float) {
        os_unfair_lock_lock(lock); shared[0] = volume; shared[1] = tone; os_unfair_lock_unlock(lock)
    }

    /// 0 bypasses the reverb completely, so the dry sound is untouched.
    func set(reverb: Float) {
        room.wetDryMix = reverb * 45
        room.bypass = reverb < 0.005
    }

    init(resources: URL) throws {
        voices.initialize(repeating: Voice(), count: 32)
        lock.initialize(to: os_unfair_lock())
        shared.initialize(repeating: 0, count: 4); shared[0] = 0.6
        let map = try JSONDecoder().decode([String: [String: [[Double]]]].self,
                                           from: Data(contentsOf: resources.appendingPathComponent("map.json")))
        for (name, kinds) in map {
            let file = try AVAudioFile(forReading: resources.appendingPathComponent("\(name).wav"))
            let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
            try file.read(into: buf)
            let n = Int(buf.frameLength)
            let mem = UnsafeMutablePointer<Float>.allocate(capacity: n + 2)
            mem.initialize(repeating: 0, count: n + 2)
            mem.update(from: buf.floatChannelData![0], count: n)
            func cut(_ k: String) -> [Slice] {
                (kinds[k] ?? []).map { Slice(start: Int($0[0] * Self.rate), count: min(Int($0[1] * Self.rate), n - Int($0[0] * Self.rate))) }
            }
            packs[name] = Pack(samples: mem, down: cut("down"), up: cut("up"))
        }
        let fmt = AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 2)!
        let voices = self.voices, lock = self.lock, shared = self.shared
        let node = AVAudioSourceNode(format: fmt) { _, _, frames, list in
            let out = UnsafeMutableAudioBufferListPointer(list)
            let L = out[0].mData!.assumingMemoryBound(to: Float.self)
            let R = out[1].mData!.assumingMemoryBound(to: Float.self)
            os_unfair_lock_lock(lock)
            let vol = shared[0], tone = shared[1]
            for i in 0..<Int(frames) {
                var l: Float = 0, r: Float = 0
                for v in 0..<32 {
                    guard let d = voices[v].data else { continue }
                    let p = voices[v].pos, k = Int(p), f = Float(p - Double(k))
                    let s = d[k] + (d[k + 1] - d[k]) * f
                    l += s * voices[v].l; r += s * voices[v].r
                    voices[v].pos += voices[v].rate
                    if voices[v].pos >= voices[v].end { voices[v].data = nil }
                }
                shared[2] += 0.22 * (l - shared[2]); shared[3] += 0.22 * (r - shared[3])
                if tone < 0 { l += (shared[2] - l) * -tone; r += (shared[3] - r) * -tone }
                else { l += (l - shared[2]) * tone; r += (r - shared[3]) * tone }
                L[i] = tanhf(l * vol * 1.3); R[i] = tanhf(r * vol * 1.3)
            }
            os_unfair_lock_unlock(lock)
            return noErr
        }
        engine.attach(node)
        engine.attach(room)
        room.loadFactoryPreset(.mediumHall)
        engine.connect(node, to: room, format: fmt)
        engine.connect(room, to: engine.mainMixerNode, format: fmt)
        set(reverb: 0)
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
            self?.queue.async { self?.wake() }   // headphones plugged in, output switched
        }
    }

    private func wake() {
        if !engine.isRunning { engine.prepare(); try? engine.start() }
        idle?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.engine.pause() } // let the audio hardware sleep
        idle = w
        queue.asyncAfter(deadline: .now() + 90, execute: w)
    }

    func press(_ key: Int, isDown: Bool, live: Bool = true) {
        queue.async { self.fire(key, isDown, live) }
    }
    func flush() { queue.sync {} }

    private func fire(_ key: Int, _ isDown: Bool, _ live: Bool) {
        guard let p = packs[pack], !p.down.isEmpty else { return }
        if live { wake() }
        let i: Int
        if isDown {
            var n = Int.random(in: 0..<p.down.count)
            if n == last { n = (n + 1) % p.down.count }
            last = n; held[key] = n; i = n
        } else {
            guard let h = held.removeValue(forKey: key), releases, !p.up.isEmpty else { return }
            i = h % p.up.count
        }
        let s = isDown ? p.down[i % p.down.count] : p.up[i]
        let pan = Keys.pan(key) * spread
        let gain = Float.random(in: 0.86...1)
        os_unfair_lock_lock(lock)
        voices[next] = Voice(data: p.samples, pos: Double(s.start), end: Double(s.start + s.count - 1),
                             rate: Keys.weight(key) * Double.random(in: 0.97...1.03),
                             l: gain * min(1, 1 - pan), r: gain * min(1, 1 + pan))
        os_unfair_lock_unlock(lock)
        next = (next + 1) % 32
    }
}

/// Only the physical position of a key matters here. Characters are never looked up.
enum Keys {
    static let mouse = 1000
    private static let rows: [[Int]] = [
        [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24, 51],
        [48, 12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42],
        [57, 0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39, 36],
        [56, 6, 7, 8, 9, 11, 45, 46, 43, 47, 44, 60],
        [63, 59, 58, 55, 49, 54, 61, 123, 125, 124]]
    private static let table: [Int: Float] = {
        var t: [Int: Float] = [:]
        for r in rows { for (i, k) in r.enumerated() { t[k] = Float(i) / Float(r.count - 1) * 2 - 1 } }
        t[49] = 0
        return t
    }()
    static func pan(_ k: Int) -> Float { table[k] ?? 0 }
    static func weight(_ k: Int) -> Double {
        switch k {
        case 49: return 0.80                       // space
        case 36, 76: return 0.86                   // return
        case 51, 48, 56, 60, 57: return 0.92       // delete, tab, shifts, caps
        case mouse: return 1.25
        default: return 1
        }
    }
}
