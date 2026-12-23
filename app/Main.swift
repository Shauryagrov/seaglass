import SwiftUI
import ServiceManagement

struct Piece: Identifiable {
    let id: String, name: String, note: String, color: Color, seed: UInt64
    static let all: [Piece] = [
        .init(id: "driftwood", name: "Driftwood", note: "Low and round", color: .init(red: 0.74, green: 0.86, blue: 0.82), seed: 3),
        .init(id: "shingle", name: "Shingle", note: "Dry and quick", color: .init(red: 0.93, green: 0.95, blue: 0.92), seed: 11),
        .init(id: "spindrift", name: "Spindrift", note: "Crisp blue switches", color: .init(red: 0.24, green: 0.52, blue: 0.82), seed: 7),
        .init(id: "kelp", name: "Kelp", note: "Soft mechanical", color: .init(red: 0.10, green: 0.45, blue: 0.30), seed: 19),
        .init(id: "whitecap", name: "Whitecap", note: "Bright and clicky", color: .init(red: 0.42, green: 0.80, blue: 0.84), seed: 23),
        .init(id: "frost", name: "Frost", note: "Crisp and glassy", color: .init(red: 0.76, green: 0.85, blue: 0.98), seed: 47),
        .init(id: "lantern", name: "Lantern", note: "Buckling springs", color: .init(red: 0.67, green: 0.59, blue: 0.83), seed: 37),
        .init(id: "purser", name: "Purser", note: "Manual typewriter", color: .init(red: 0.70, green: 0.22, blue: 0.20), seed: 41),
        .init(id: "pearl", name: "Pearl", note: "Creamy and cushioned", color: .init(red: 0.95, green: 0.78, blue: 0.82), seed: 43)]
}

struct Pebble: Shape {
    let seed: UInt64
    func path(in r: CGRect) -> Path {
        var s = seed
        func rnd() -> CGFloat { s = (s &* 48271) % 2147483647; return CGFloat(s) / 2147483647 }
        for _ in 0..<3 { _ = rnd() }
        let n = 7
        let pts = (0..<n).map { i -> CGPoint in
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi, k = 0.82 + rnd() * 0.18
            return CGPoint(x: r.midX + cos(a) * r.width / 2 * k, y: r.midY + sin(a) * r.height / 2 * k)
        }
        var p = Path(); p.move(to: pts[0])
        for i in 0..<n {
            let a = pts[(i + n - 1) % n], b = pts[i], c = pts[(i + 1) % n], d = pts[(i + 2) % n]
            p.addCurve(to: c, control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                       control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
        }
        p.closeSubpath(); return p
    }
}

@MainActor final class Model: ObservableObject {
    let mixer: Mixer, listener = Listener(), updater = Updater()
    private let d = UserDefaults.standard
    @Published var on: Bool { didSet { d.set(on, forKey: "on"); apply() } }
    @Published var pack: String { didSet { d.set(pack, forKey: "pack"); apply() } }
    @Published var volume: Double { didSet { d.set(volume, forKey: "volume"); apply() } }
    @Published var tone: Double { didSet { d.set(tone, forKey: "tone"); apply() } }
    @Published var spread: Double { didSet { d.set(spread, forKey: "spread"); apply() } }
    @Published var reverb: Double { didSet { d.set(reverb, forKey: "reverb"); apply() } }
    @Published var releases: Bool { didSet { d.set(releases, forKey: "releases"); apply() } }
    @Published var clicks: Bool { didSet { d.set(clicks, forKey: "clicks"); apply() } }
    @Published var login = SMAppService.mainApp.status == .enabled
    @Published var allowed = Listener.allowed
    @Published var ready = false

    init(mixer: Mixer) {
        self.mixer = mixer
        d.register(defaults: ["on": true, "pack": "driftwood", "volume": 0.6, "tone": 0.0, "spread": 0.5, "reverb": 0.0, "releases": true, "clicks": false])
        on = d.bool(forKey: "on"); reverb = d.double(forKey: "reverb")
        let saved = d.string(forKey: "pack")! // Frost took the place of Buoy in 1.4
        pack = Piece.all.contains { $0.id == saved } ? saved : saved == "buoy" ? "frost" : "driftwood"; volume = d.double(forKey: "volume")
        tone = d.double(forKey: "tone"); spread = d.double(forKey: "spread")
        releases = d.bool(forKey: "releases"); clicks = d.bool(forKey: "clicks")
        apply()
    }
    func begin() {
        let gate = self.gate, mixer = self.mixer
        listener.onKey = { k, down in if gate.pointee { mixer.press(k, isDown: down) } }
        listener.onToggle = { [weak self] in DispatchQueue.main.async { self?.on.toggle() } }
        closeOthers()
        updater.reopen = { [weak self] in self?.relaunch("--updated") }
        updater.announce = { [weak self] in if let self { UpdateWindow.show(self.updater) } }
        updater.start()
        if CommandLine.arguments.contains("--update") { Task { await updater.check(); updater.install() } }
        listener.registerHotKey()
        check()
        // Keeps watching, so the welcome window and menu react when the switch is flipped.
        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        // Also shown once when it first works: macOS may have done the reopening, and people should see that it's on.
        if !ready || !d.bool(forKey: "confirmed") || CommandLine.arguments.contains("--reopened") || CommandLine.arguments.contains("--updated") { WelcomeWindow.show(self) }
        d.set(ready, forKey: "confirmed")
    }
    private func check() {
        let a = Listener.allowed
        if a { listener.start() }
        if allowed != a { allowed = a }
        let r = a && listener.running
        if ready != r { ready = r }
        // Reopen once the switch is on. A copy that was just reopened never does it again, so this can't loop.
        if !r, asked || WelcomeWindow.isOpen, !CommandLine.arguments.contains("--reopened") || asked {
            guard !asking else { return }
            asking = true
            freshCheck { yes in self.asking = false; if yes, !self.ready { self.relaunch() } }
        }
    }
    @Published var asked = false
    private var asking = false, reopening = false
    /// macOS often keeps telling a running app "no" after the switch is flipped, so ask from a fresh process.
    private func freshCheck(_ then: @escaping @MainActor (Bool) -> Void) {
        let p = Process(); p.executableURL = Bundle.main.executableURL; p.arguments = ["--allowed"]
        p.terminationHandler = { p in
            let yes = p.terminationStatus == 0
            DispatchQueue.main.async { MainActor.assumeIsolated { then(yes) } }
        }
        do { try p.run() } catch { then(false) }
    }
    func openSettings() {
        guard !asked else { return showSettings() }
        freshCheck { yes in if yes { self.relaunch() } else { self.clearAndAsk() } }
    }
    private func clearAndAsk() {
        // A switch left by an older copy looks on but doesn't count for this one: clear it, then ask again.
        let t = Process(); t.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        t.arguments = ["reset", "ListenEvent", Bundle.main.bundleIdentifier ?? "app.web.seaglass"]
        t.standardOutput = FileHandle.nullDevice; t.standardError = FileHandle.nullDevice
        t.terminationHandler = { _ in DispatchQueue.main.async { MainActor.assumeIsolated {
            Listener.ask() // puts Seaglass in the list, so there is a switch to flip
            self.asked = true; self.showSettings()
        } } }
        do { try t.run() } catch { Listener.ask(); asked = true; showSettings() }
    }
    private func showSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }
    func relaunch(_ why: String = "--reopened") {
        guard !reopening else { return }
        reopening = true
        let c = NSWorkspace.OpenConfiguration(); c.createsNewApplicationInstance = true; c.arguments = [why]
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: c) { app, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { if app != nil { NSApp.terminate(nil) } else { self.reopening = false } } }
        }
    }
    /// Only one Seaglass at a time: a second copy would double every sound and confuse the permission.
    private func closeOthers() {
        for a in NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "") where a != .current { a.terminate() }
    }
    private let gate: UnsafeMutablePointer<Bool> = { let p = UnsafeMutablePointer<Bool>.allocate(capacity: 1); p.initialize(to: true); return p }()
    private func apply() {
        gate.pointee = on; mixer.pack = pack; mixer.spread = Float(spread); mixer.releases = releases
        listener.clicks = clicks; mixer.set(volume: Float(volume), tone: Float(tone))
        mixer.set(reverb: Float(reverb))
    }
    func choose(_ p: Piece) {
        pack = p.id
        for (i, k) in [2, 14, 37, 49].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.15) { self.mixer.press(k, isDown: true) }
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.15 + 0.08) { self.mixer.press(k, isDown: false) }
        }
    }
    func setLogin(_ v: Bool) {
        do { if v { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { NSSound.beep() }
        login = SMAppService.mainApp.status == .enabled
    }
}

struct Panel: View {
    @ObservedObject var m: Model
    var current: Piece { Piece.all.first { $0.id == m.pack } ?? Piece.all[0] }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(current.name).font(.system(size: 20, weight: .semibold, design: .rounded))
                    Text(current.note).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Sound", isOn: $m.on).labelsHidden().toggleStyle(.switch).help("Control-Option-G")
            }
            if !m.allowed {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Seaglass can’t hear other apps yet. Turn it on in Input Monitoring.").font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                    Button("Open Input Monitoring") { m.openSettings() }
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
            }
            UpdateBanner(u: m.updater)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 10) {
                ForEach(Piece.all) { p in
                    Button { m.choose(p) } label: {
                        VStack(spacing: 5) {
                            Pebble(seed: p.seed).fill(p.color.opacity(0.8))
                                .overlay(Pebble(seed: p.seed).fill(LinearGradient(colors: [.white.opacity(0.5), .clear], startPoint: .top, endPoint: .center)))
                                .overlay(Pebble(seed: p.seed).stroke(.white.opacity(0.65), lineWidth: 1))
                                .frame(width: 50, height: 38)
                                .shadow(color: .black.opacity(0.18), radius: 3, y: 2)
                            Text(p.name).font(.system(size: 11, weight: p.id == m.pack ? .semibold : .regular))
                        }
                        .padding(.vertical, 8).frame(maxWidth: .infinity)
                        .background(p.id == m.pack ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("\(p.name), \(p.note)")
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                row("Volume", $m.volume, 0...1); row("Tone", $m.tone, -1...1); row("Spread", $m.spread, 0...1); row("Reverb", $m.reverb, 0...1)
            }
            VStack(spacing: 8) {
                line("Key release sounds", $m.releases); line("Mouse clicks", $m.clicks)
                line("Open at login", Binding(get: { m.login }, set: { m.setLogin($0) }))
            }
            HStack {
                Text("⌃⌥G turns sound on and off").foregroundStyle(.secondary)
                Spacer()
                Button("Help") { WelcomeWindow.show(m) }
                Button("Quit") { NSApp.terminate(nil) }
            }.font(.system(size: 11))
        }
        .font(.system(size: 13)).padding(18).frame(width: 330)
    }
    func row(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double>) -> some View {
        GridRow { Text(t); Slider(value: v, in: r).accessibilityLabel(t) }
    }
    func line(_ t: String, _ v: Binding<Bool>) -> some View {
        HStack { Text(t); Spacer(); Toggle(t, isOn: v).labelsHidden().toggleStyle(.switch).controlSize(.mini) }
    }
}

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) {
        MainActor.assumeIsolated {
            if let i = CommandLine.arguments.firstIndex(of: "--snapshot") { Checks.snapshot(CommandLine.arguments[i + 1]); exit(0) }
            if let i = CommandLine.arguments.firstIndex(of: "--verify") { Checks.verify(CommandLine.arguments[i + 1]) }
            if let i = CommandLine.arguments.firstIndex(of: "--snapshot-welcome") { Checks.welcome(CommandLine.arguments[i + 1]); exit(0) }
            SeaglassApp.model.begin()
        }
    }
    // Opening the app again (Finder, Spotlight, Launchpad) brings the window back, since there is no Dock icon.
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool {
        MainActor.assumeIsolated { WelcomeWindow.show(SeaglassApp.model) }
        return false
    }
}

@main struct SeaglassApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    @MainActor static let model: Model = {
        if CommandLine.arguments.contains("--allowed") { exit(Listener.allowed ? 0 : 1) } // see Model.freshCheck
        do { return Model(mixer: try Mixer(resources: Bundle.main.resourceURL!)) } catch { fatalError("Sounds missing: \(error)") }
    }()
    @ObservedObject private var m = SeaglassApp.model
    init() { if CommandLine.arguments.contains("--selftest") { Checks.audio() } }
    var body: some Scene {
        MenuBarExtra { Panel(m: m) } label: { Image(systemName: m.on ? "drop.fill" : "drop") }
            .menuBarExtraStyle(.window)
    }
}
