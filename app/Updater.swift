import AppKit
import Security
import SwiftUI

/// One-click updates. Asks the site for the newest build number, and only ever installs a copy that is
/// signed by the same developer as the one running.
@MainActor final class Updater: ObservableObject {
    struct Release: Codable, Equatable { let version: String, build: Int, notes: String }
    enum State: Equatable { case idle, available(Release), working(Release), failed(Release) }
    @Published private(set) var state = State.idle
    var reopen: () -> Void = {}
    var announce: () -> Void = {}

    nonisolated private static let site = URL(string: "https://seaglasskeys.web.app/")!
    nonisolated static var build: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0 }
    nonisolated static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    func start() {
        Task {
            try? await Task.sleep(for: .seconds(4))
            while !Task.isCancelled { await check(); try? await Task.sleep(for: .seconds(6 * 3600)) }
        }
    }
    func check() async {
        if case .working = state { return }
        guard let r = await Self.latest(), r.build > Self.build else { return }
        state = .available(r)
        // The window appears once per release. After that the menu keeps the reminder.
        if UserDefaults.standard.integer(forKey: "announced") < r.build {
            UserDefaults.standard.set(r.build, forKey: "announced"); announce()
        }
    }
    func install() {
        let r: Release
        switch state { case .available(let x), .failed(let x): r = x; default: return }
        let here = Bundle.main.bundleURL
        // Running from the disk image or a read-only spot: nothing to swap, so hand over to the site.
        guard !here.path.hasPrefix("/Volumes/"), !here.path.contains("/AppTranslocation/"),
              FileManager.default.isWritableFile(atPath: here.deletingLastPathComponent().path) else { openSite(); return }
        state = .working(r)
        Task {
            do { try await Self.fetchAndSwap(here); reopen() }
            catch { NSLog("Seaglass update failed: \(error)"); state = .failed(r) }
        }
    }
    func openSite() { NSWorkspace.shared.open(Self.site) }

    private struct Problem: Error { let what: String; init(_ w: String) { what = w } }
    nonisolated private static func latest() async -> Release? {
        var q = URLRequest(url: site.appending(path: "version.json")); q.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (d, a) = try? await URLSession.shared.data(for: q), (a as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(Release.self, from: d)
    }
    nonisolated private static func fetchAndSwap(_ here: URL) async throws {
        let fm = FileManager.default
        var q = URLRequest(url: site.appending(path: "Seaglass.dmg")); q.cachePolicy = .reloadIgnoringLocalCacheData
        let (got, a) = try await URLSession.shared.download(for: q)
        guard (a as? HTTPURLResponse)?.statusCode == 200 else { throw Problem("download") }
        let box = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: here, create: true)
        defer { try? fm.removeItem(at: box) }
        let dmg = box.appending(path: "new.dmg"), mount = box.appending(path: "disk"), fresh = box.appending(path: "Seaglass.app")
        try fm.moveItem(at: got, to: dmg)
        try fm.createDirectory(at: mount, withIntermediateDirectories: true)
        try run("/usr/bin/hdiutil", "attach", "-quiet", "-nobrowse", "-readonly", "-mountpoint", mount.path, dmg.path)
        defer { try? run("/usr/bin/hdiutil", "detach", "-quiet", "-force", mount.path) }
        try run("/usr/bin/ditto", mount.appending(path: "Seaglass.app").path, fresh.path)
        try verify(fresh) // checks our own copy, the one that is about to be used
        _ = try fm.replaceItemAt(here, withItemAt: fresh)
    }
    /// Same developer and same app as the copy running now, unmodified, and newer.
    nonisolated static func verify(_ app: URL, newer: Bool = true) throws {
        var me: SecCode?, mine: SecStaticCode?, rule: SecRequirement?, code: SecStaticCode?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me, SecCodeCopyStaticCode(me, [], &mine) == errSecSuccess, let mine,
              SecCodeCopyDesignatedRequirement(mine, [], &rule) == errSecSuccess, let rule else { throw Problem("own signature") }
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { throw Problem("unsigned") }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode)
        let r = SecStaticCodeCheckValidity(code, flags, rule)
        guard r == errSecSuccess else { throw Problem("signature \(r)") }
        let info = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist"))
        guard !newer || (Int(info?["CFBundleVersion"] as? String ?? "") ?? 0) > build else { throw Problem("not newer") }
    }
    nonisolated private static func run(_ tool: String, _ args: String...) throws {
        let p = Process(); p.executableURL = URL(fileURLWithPath: tool); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw Problem(tool) }
    }
}

struct UpdateButtons: View {
    @ObservedObject var u: Updater
    var body: some View {
        switch u.state {
        case .idle: EmptyView()
        case .available: Button("Update") { u.install() }.buttonStyle(.borderedProminent).tint(Color(red: 0.06, green: 0.35, blue: 0.33))
        case .working: HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Updating. Seaglass will reopen by itself.") }
        case .failed:
            VStack(alignment: .leading, spacing: 6) {
                Text("The update didn’t finish. Your Seaglass is unchanged.").fixedSize(horizontal: false, vertical: true)
                HStack { Button("Try again") { u.install() }; Button("Open the website") { u.openSite() } }
            }
        }
    }
}
/// In the menu.
struct UpdateBanner: View {
    @ObservedObject var u: Updater
    var body: some View {
        if let r = u.release {
            VStack(alignment: .leading, spacing: 8) {
                Text("Seaglass \(r.version) is ready").fontWeight(.semibold)
                UpdateButtons(u: u)
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}
/// Its own small window, shown once per release.
struct UpdateNews: View {
    @ObservedObject var u: Updater
    var close: () -> Void
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text("A new Seaglass is ready").font(.system(size: 20, weight: .semibold, design: .rounded))
                if let r = u.release { Text("\(r.version): \(r.notes)").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                HStack(spacing: 10) {
                    UpdateButtons(u: u)
                    if case .available = u.state { Button("Later", action: close) }
                }.controlSize(.large).padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 14)).padding(24).padding(.top, 4).frame(width: 440)
    }
}
extension Updater {
    var release: Release? {
        switch state { case .idle: nil; case .available(let r), .working(let r), .failed(let r): r }
    }
    /// For drawing previews only.
    func preview() { state = .available(.init(version: "1.5", build: 999, notes: "What changed goes here.")) }
}
@MainActor enum UpdateWindow {
    private static var window: NSWindow?
    static func show(_ u: Updater) {
        if window == nil {
            let host = NSHostingController(rootView: UpdateNews(u: u) { window?.close() })
            host.sizingOptions = .preferredContentSize
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.title = "Seaglass update"; w.titleVisibility = .hidden; w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false; w.isMovableByWindowBackground = true
            window = w; w.center()
        }
        window?.orderFrontRegardless() // visible, but never takes the keyboard from what you're typing
    }
}
