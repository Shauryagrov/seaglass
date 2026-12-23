import SwiftUI

/// Opens with the app: says it is running, where it lives, and which switch it still needs.
struct Welcome: View {
    @ObservedObject var m: Model
    var close: () -> Void
    @State private var trying = ""
    @FocusState private var typing: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(!m.ready ? "Seaglass is open" : CommandLine.arguments.contains("--updated") ? "Updated to \(Updater.version)" : "You’re all set").font(.system(size: 24, weight: .semibold, design: .rounded))
                    Text(m.ready ? "Type in any app to hear it." : "One switch to go before you hear it.").foregroundStyle(.secondary)
                }
            }
            step(done: true, "It lives in your menu bar") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Look for the stone \(Text(Image(nsImage: Mark.on)).baselineOffset(-4)) at the top right of your screen.")
                    if #available(macOS 26, *) { Text("Don’t see it? Turn on Seaglass in System Settings, under Menu Bar.") } // older versions have no such switch
                }.fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary)
            }
            step(done: m.ready, "Turn on Input Monitoring") {
                VStack(alignment: .leading, spacing: 10) {
                    Text(m.ready ? "Seaglass can hear key presses in every app."
                         : m.asked ? "Switch on Seaglass in the list. If macOS asks, click Quit & Reopen. It comes back by itself."
                         : "macOS keeps Seaglass silent in other apps until you do. In the list, switch on Seaglass.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if !m.ready {
                        HStack(spacing: 10) {
                            Button("Open System Settings") { m.openSettings() }
                                .buttonStyle(.borderedProminent).tint(Color(red: 0.06, green: 0.35, blue: 0.33))
                            if m.asked { Button("I turned it on") { m.relaunch() } }
                        }.controlSize(.large)
                    }
                }
            }
            if m.ready {
                TextField("Try it: type something here", text: $trying).textFieldStyle(.roundedBorder).controlSize(.large).focused($typing)
                    .onAppear { typing = true }
            }
            HStack {
                Text("It never saves what you type.").font(.system(size: 12)).foregroundStyle(.secondary)
                Spacer()
                Button(m.ready ? "Done" : "Later", action: close).controlSize(.large)
            }
        }
        .font(.system(size: 14)).padding(26).frame(width: 440)
    }
    func step<V: View>(done: Bool, _ title: String, @ViewBuilder _ detail: () -> V) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.system(size: 20))
                .foregroundStyle(done ? Color(red: 0.10, green: 0.52, blue: 0.42) : .secondary)
                .accessibilityLabel(done ? "Done" : "To do")
            VStack(alignment: .leading, spacing: 5) { Text(title).font(.system(size: 15, weight: .semibold)); detail() }
            Spacer(minLength: 0)
        }
        .padding(14).background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
    }
}

@MainActor enum WelcomeWindow {
    private static var window: NSWindow?
    static var isOpen: Bool { window?.isVisible ?? false }
    static func show(_ m: Model) {
        if window == nil {
            let host = NSHostingController(rootView: Welcome(m: m) { window?.close() })
            host.sizingOptions = .preferredContentSize
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.title = "Seaglass"; w.titleVisibility = .hidden; w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false; w.isMovableByWindowBackground = true
            window = w; w.center()
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
