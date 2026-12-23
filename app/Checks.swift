import AppKit
import AVFoundation
import SwiftUI

/// Built-in checks: `Seaglass --selftest` renders every sound offline and exits non-zero if any is silent.
enum Checks {
    static func audio() -> Never {
        do {
            let mx = try Mixer(resources: Bundle.main.resourceURL!)
            let fmt = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
            try mx.engine.enableManualRenderingMode(.offline, format: fmt, maximumFrameCount: 512)
            try mx.engine.start()
            let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: 512)!
            var ok = mx.packs.count == Piece.all.count
            func peak(_ blocks: Int) throws -> (Float, Float) {
                var l: Float = 0, r: Float = 0
                for _ in 0..<blocks {
                    _ = try mx.engine.renderOffline(512, to: buf)
                    for i in 0..<512 { l = max(l, abs(buf.floatChannelData![0][i])); r = max(r, abs(buf.floatChannelData![1][i])) }
                }
                return (l, r)
            }
            for name in mx.packs.keys.sorted() {
                mx.pack = name; mx.spread = 1
                mx.press(12, isDown: true, live: false); mx.flush(); let d = try peak(40)
                mx.press(12, isDown: false, live: false); mx.flush(); let u = try peak(40)
                let quiet = try peak(4)
                let good = d.0 > 0.1 && d.0 > d.1 * 2 && u.0 > 0.02 && u.0 < d.0 && quiet.0 < 0.001 && d.0 <= 1
                ok = ok && good
                print("\(good ? "ok  " : "FAIL") \(name) press L\(d.0) R\(d.1) release L\(u.0) after \(quiet.0)")
            }
            // Reverb: a tail that fades out, never clips, and leaves nothing behind when set back to 0.
            mx.pack = "frost"
            func tail(_ v: Float) throws -> (Float, Float, Float) {
                mx.set(reverb: v); mx.press(12, isDown: true, live: false); mx.flush()
                let hit = try peak(4), after = try peak(30), end = try peak(500)
                mx.press(12, isDown: false, live: false); mx.flush(); _ = try peak(500)
                return (hit.0, after.0, end.0)
            }
            let dry = try tail(0), wet = try tail(1), back = try tail(0)
            let late = try peak(4)
            let fine = wet.0 <= 1 && wet.1 > dry.1 * 1.5 && back.2 < 0.001 && late.0 < 0.001
            ok = ok && fine
            print("\(fine ? "ok  " : "FAIL") reverb dry \(dry) wet \(wet) back \(back) left \(late.0)")
            exit(ok ? 0 : 1)
        } catch { print("FAIL \(error)"); exit(1) }
    }
    /// `Seaglass --verify some.app` says whether that app would be accepted as an update.
    static func verify(_ path: String) -> Never {
        do { try Updater.verify(URL(fileURLWithPath: path), newer: false); print("accepted"); exit(0) } catch { print("refused: \(error)"); exit(1) }
    }
    @MainActor static func snapshot(_ path: String) {
        let m = SeaglassApp.model
        draw(Panel(m: m), path); m.updater.preview(); draw(Panel(m: m), path + "-update.png"); draw(UpdateNews(u: m.updater) {}, path + "-news.png")
    }
    @MainActor static func welcome(_ path: String) {
        let m = SeaglassApp.model
        draw(Welcome(m: m) {}, path); m.asked = true; draw(Welcome(m: m) {}, path + "-asked.png"); m.ready = true; draw(Welcome(m: m) {}, path + "-ready.png")
    }
    @MainActor private static func draw<V: View>(_ view: V, _ path: String) {
        let v = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        v.frame = NSRect(origin: .zero, size: v.fittingSize)
        let w = NSWindow(contentRect: v.frame, styleMask: .borderless, backing: .buffered, defer: false)
        w.contentView = v; v.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}
