import AppKit
import Carbon.HIToolbox

final class Listener {
    var onKey: ((Int, Bool) -> Void)?
    var onToggle: (() -> Void)?
    var clicks = false
    private var tap: CFMachPort?
    private var mods = Set<Int>()
    private var hotKey: EventHotKeyRef?
    var running: Bool { tap != nil }

    static var allowed: Bool { CGPreflightListenEventAccess() }
    static func ask() { CGRequestListenEventAccess() }

    func start() {
        guard tap == nil, Self.allowed else { return }
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, .leftMouseDown, .leftMouseUp]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        let cb: CGEventTapCallBack = { _, type, event, ref in
            Unmanaged<Listener>.fromOpaque(ref!).takeUnretainedValue().handle(type, event)
            return Unmanaged.passUnretained(event)
        }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
                                        eventsOfInterest: mask, callback: cb,
                                        userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = t
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
            CGEvent.tapEnable(tap: t, enable: true)
            CFRunLoopRun()
        }
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func handle(_ type: CGEventType, _ e: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        case .keyDown, .keyUp:
            if e.getIntegerValueField(.keyboardEventAutorepeat) != 0 { return }
            onKey?(Int(e.getIntegerValueField(.keyboardEventKeycode)), type == .keyDown)
        case .flagsChanged:
            let k = Int(e.getIntegerValueField(.keyboardEventKeycode))
            if mods.remove(k) != nil { onKey?(k, false) } else { mods.insert(k); onKey?(k, true) }
            if e.flags.intersection([.maskShift, .maskCommand, .maskControl, .maskAlternate, .maskSecondaryFn, .maskAlphaShift]).isEmpty { mods.removeAll() }
        case .leftMouseDown, .leftMouseUp:
            if clicks { onKey?(Keys.mouse, type == .leftMouseDown) }
        default: break
        }
    }

    /// Control-Option-G turns the sound on and off from anywhere.
    func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, ref in
            Unmanaged<Listener>.fromOpaque(ref!).takeUnretainedValue().onToggle?(); return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        RegisterEventHotKey(UInt32(kVK_ANSI_G), UInt32(controlKey | optionKey), EventHotKeyID(signature: 0x53474C53, id: 1),
                            GetApplicationEventTarget(), 0, &hotKey)
    }
}
