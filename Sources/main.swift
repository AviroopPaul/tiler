import AppKit
import Carbon.HIToolbox
import ServiceManagement

// Tiler: tile the focused window into halves or quarters with global hotkeys.
// Carbon hotkeys (no event tap, no polling) + Accessibility API. Idle cost is zero CPU.

enum Tile: UInt32, CaseIterable {
    case left = 1, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight, full

    var title: String {
        switch self {
        case .left: return "Left Half"
        case .right: return "Right Half"
        case .top: return "Top Half"
        case .bottom: return "Bottom Half"
        case .topLeft: return "Top Left"
        case .topRight: return "Top Right"
        case .bottomLeft: return "Bottom Left"
        case .bottomRight: return "Bottom Right"
        case .full: return "Maximize"
        }
    }

    // (Carbon key code, menu key equivalent). All bound to Ctrl+Option.
    var key: (code: Int, menu: String) {
        switch self {
        case .left: return (kVK_LeftArrow, "\u{F702}")
        case .right: return (kVK_RightArrow, "\u{F703}")
        case .top: return (kVK_UpArrow, "\u{F700}")
        case .bottom: return (kVK_DownArrow, "\u{F701}")
        case .topLeft: return (kVK_ANSI_U, "u")
        case .topRight: return (kVK_ANSI_I, "i")
        case .bottomLeft: return (kVK_ANSI_J, "j")
        case .bottomRight: return (kVK_ANSI_K, "k")
        case .full: return (kVK_Return, "\r")
        }
    }

    // Target rect in AppKit coordinates (bottom-left origin) inside the visible frame.
    func rect(in f: CGRect) -> CGRect {
        let w = (f.width / 2).rounded(.down), h = (f.height / 2).rounded(.down)
        switch self {
        case .left: return CGRect(x: f.minX, y: f.minY, width: w, height: f.height)
        case .right: return CGRect(x: f.minX + w, y: f.minY, width: f.width - w, height: f.height)
        case .top: return CGRect(x: f.minX, y: f.minY + h, width: f.width, height: f.height - h)
        case .bottom: return CGRect(x: f.minX, y: f.minY, width: f.width, height: h)
        case .topLeft: return CGRect(x: f.minX, y: f.minY + h, width: w, height: f.height - h)
        case .topRight: return CGRect(x: f.minX + w, y: f.minY + h, width: f.width - w, height: f.height - h)
        case .bottomLeft: return CGRect(x: f.minX, y: f.minY, width: w, height: h)
        case .bottomRight: return CGRect(x: f.minX + w, y: f.minY, width: f.width - w, height: h)
        case .full: return f
        }
    }
}

func focusedWindow() -> (app: AXUIElement, window: AXUIElement)? {
    guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
    let app = AXUIElementCreateApplication(pid)
    var ref: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &ref) == .success,
          let win = ref else { return nil }
    return (app, win as! AXUIElement)
}

func axFrame(_ win: AXUIElement) -> CGRect? {
    var p: CFTypeRef?, s: CFTypeRef?
    guard AXUIElementCopyAttributeValue(win, kAXPositionAttribute as CFString, &p) == .success,
          AXUIElementCopyAttributeValue(win, kAXSizeAttribute as CFString, &s) == .success else { return nil }
    var pos = CGPoint.zero, size = CGSize.zero
    AXValueGetValue(p as! AXValue, .cgPoint, &pos)
    AXValueGetValue(s as! AXValue, .cgSize, &size)
    return CGRect(origin: pos, size: size)
}

func setAX(_ win: AXUIElement, size: CGSize) {
    var v = size
    if let ax = AXValueCreate(.cgSize, &v) { AXUIElementSetAttributeValue(win, kAXSizeAttribute as CFString, ax) }
}

func setAX(_ win: AXUIElement, position: CGPoint) {
    var v = position
    if let ax = AXValueCreate(.cgPoint, &v) { AXUIElementSetAttributeValue(win, kAXPositionAttribute as CFString, ax) }
}

func apply(_ tile: Tile) {
    guard AXIsProcessTrusted() else { requestAccess(); return }
    guard let (app, win) = focusedWindow(), let cur = axFrame(win) else { return }

    // AX uses a top-left origin anchored to the primary screen; AppKit uses bottom-left.
    let primaryH = NSScreen.screens.first?.frame.height ?? 0
    let center = CGPoint(x: cur.midX, y: primaryH - cur.midY)
    let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main
    guard let vis = screen?.visibleFrame else { return }

    let r = tile.rect(in: vis)
    let origin = CGPoint(x: r.minX, y: primaryH - r.maxY)

    // Apps with "enhanced UI" (e.g. after VoiceOver) animate resizes; switch it off briefly.
    let enhanced = "AXEnhancedUserInterface" as CFString
    var e: CFTypeRef?
    let wasEnhanced = AXUIElementCopyAttributeValue(app, enhanced, &e) == .success && (e as? Bool) == true
    if wasEnhanced { AXUIElementSetAttributeValue(app, enhanced, kCFBooleanFalse) }

    // Size, move, size again: handles windows crossing screens and min-size clamps.
    setAX(win, size: r.size)
    setAX(win, position: origin)
    setAX(win, size: r.size)

    if wasEnhanced { AXUIElementSetAttributeValue(app, enhanced, kCFBooleanTrue) }
}

func requestAccess() {
    let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    _ = AXIsProcessTrustedWithOptions(opts)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var item: NSStatusItem!
    var loginItem: NSMenuItem!

    func applicationDidFinishLaunching(_ n: Notification) {
        if !AXIsProcessTrusted() { requestAccess() }
        registerHotKeys()

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let img = NSImage(systemSymbolName: "rectangle.split.2x2", accessibilityDescription: "Tiler")
        img?.isTemplate = true
        item.button?.image = img

        let menu = NSMenu()
        for t in Tile.allCases {
            if t == .topLeft || t == .full { menu.addItem(.separator()) }
            let mi = NSMenuItem(title: t.title, action: #selector(tileFromMenu(_:)), keyEquivalent: t.key.menu)
            mi.keyEquivalentModifierMask = [.control, .option]
            mi.tag = Int(t.rawValue)
            mi.target = self
            menu.addItem(mi)
        }
        menu.addItem(.separator())
        loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(loginItem)
        menu.addItem(NSMenuItem(title: "Quit Tiler", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
    }

    @objc func tileFromMenu(_ sender: NSMenuItem) {
        if let t = Tile(rawValue: UInt32(sender.tag)) { apply(t) }
    }

    @objc func toggleLogin() {
        let svc = SMAppService.mainApp
        do {
            if svc.status == .enabled { try svc.unregister() } else { try svc.register() }
        } catch { NSLog("Tiler login item: \(error)") }
        loginItem.state = svc.status == .enabled ? .on : .off
    }

    func registerHotKeys() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            if let t = Tile(rawValue: id.id) { apply(t) }
            return noErr
        }, 1, &spec, nil, nil)

        let mods = UInt32(controlKey | optionKey)
        for t in Tile.allCases {
            var ref: EventHotKeyRef?
            RegisterEventHotKey(UInt32(t.key.code), mods, EventHotKeyID(signature: 0x54494C52, id: t.rawValue),
                                GetApplicationEventTarget(), 0, &ref)
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
