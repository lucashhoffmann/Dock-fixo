// DockFixo: keeps the macOS Dock (bottom position) on one chosen display.
// Coordinates are CoreGraphics global ones: origin top-left, y grows downwards.
import AppKit
import ServiceManagement

// MARK: - Geometry (pure, covered by --selftest)

let edgeMargin: CGFloat = 3  // px kept between the cursor and a guarded bottom edge; raise if the Dock still escapes

/// Guarded position for the cursor, or nil when the event needs no change.
func clamped(_ p: CGPoint, target: CGRect, displays: [CGRect]) -> CGPoint? {
    guard let d = displays.first(where: { $0.contains(p) }), d != target, p.y > d.maxY - edgeMargin else { return nil }
    // Another display sits right below: let the cursor cross, the Dock cannot open here.
    if displays.contains(where: { $0.contains(CGPoint(x: p.x, y: d.maxY + 1)) }) { return nil }
    return CGPoint(x: p.x, y: d.maxY - edgeMargin)
}

/// Point on the bottom edge with no display below, closest to the centre. nil: macOS cannot show the Dock there.
func dockTrigger(_ d: CGRect, displays: [CGRect]) -> CGPoint? {
    stride(from: d.minX + 2, to: d.maxX - 2, by: 2)
        .filter { x in !displays.contains { $0.contains(CGPoint(x: x, y: d.maxY + 1)) } }
        .min { abs($0 - d.midX) < abs($1 - d.midX) }
        .map { CGPoint(x: $0, y: d.maxY - 1) }
}

func selfTest() {
    let mi = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let side = CGRect(x: -1600, y: 180, width: 1600, height: 900)
    let below = CGRect(x: 0, y: 1080, width: 1600, height: 900)
    precondition(clamped(CGPoint(x: -10, y: 1079), target: mi, displays: [mi, side]) == CGPoint(x: -10, y: 1077))
    precondition(clamped(CGPoint(x: -10, y: 900), target: mi, displays: [mi, side]) == nil)
    precondition(clamped(CGPoint(x: 10, y: 1079), target: mi, displays: [mi, side]) == nil)
    precondition(clamped(CGPoint(x: 10, y: 1079), target: below, displays: [mi, below]) == nil)  // may cross down
    precondition(clamped(CGPoint(x: 1800, y: 1079), target: below, displays: [mi, below]) != nil)  // uncovered part
    precondition(dockTrigger(mi, displays: [mi, side])!.x == 960)
    precondition(dockTrigger(mi, displays: [mi, below])!.x >= 1600)
    let wide = CGRect(x: -100, y: 1080, width: 3000, height: 900)
    precondition(dockTrigger(mi, displays: [mi, wide]) == nil)
    print("selftest ok")
}

// MARK: - System queries

struct Display { let id: CGDirectDisplayID, uuid: String, name: String, bounds: CGRect }

func currentDisplays() -> [Display] {
    NSScreen.screens.compactMap { s in
        guard let id = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let u = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
        return Display(id: id, uuid: CFUUIDCreateString(nil, u) as String, name: s.localizedName, bounds: CGDisplayBounds(id))
    }
}

func dockIsAtBottom() -> Bool {
    (UserDefaults(suiteName: "com.apple.dock")?.string(forKey: "orientation") ?? "bottom") == "bottom"
}

/// Display currently holding the Dock, read through Accessibility (also works with auto-hide).
func dockDisplay(_ displays: [Display]) -> Display? {
    guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return nil }
    func attr(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
    }
    let app = AXUIElementCreateApplication(dock.processIdentifier)
    guard let list = (attr(app, kAXChildrenAttribute) as? [AXUIElement])?.first,
          let pos = attr(list, kAXPositionAttribute), let size = attr(list, kAXSizeAttribute) else { return nil }
    var p = CGPoint.zero, s = CGSize.zero
    AXValueGetValue(pos as! AXValue, .cgPoint, &p)
    AXValueGetValue(size as! AXValue, .cgSize, &s)
    let x = p.x + s.width / 2
    // A visible Dock touches the bottom edge from above, a hidden one from below.
    return displays.filter { $0.bounds.minX <= x && x < $0.bounds.maxX }
        .min { abs($0.bounds.maxY - (p.y + s.height / 2)) < abs($1.bounds.maxY - (p.y + s.height / 2)) }
}

// MARK: - App

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let prefs = UserDefaults.standard
    var displays: [Display] = []
    var tap: CFMachPort?
    var moving = false
    var pendingRestore: DispatchWorkItem?

    var enabled: Bool { prefs.object(forKey: "enabled") as? Bool ?? true }
    var target: Display? { displays.first { $0.uuid == prefs.string(forKey: "target") } }

    func applicationDidFinishLaunching(_: Notification) {
        displays = currentDisplays()
        if prefs.string(forKey: "target") == nil {
            prefs.set(displays.first { CGDisplayIsMain($0.id) != 0 }?.uuid, forKey: "target")
        }
        item.menu = NSMenu()
        item.menu?.delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(screensChanged),
            name: NSWorkspace.didWakeNotification, object: nil)
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        // Follows permission changes: an active tap left behind after revocation can stall mouse input.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.syncTap() }
        RunLoop.main.add(timer, forMode: .common)
        syncTap()
    }

    func syncTap() {
        let wanted = enabled && AXIsProcessTrusted()
        if wanted, tap == nil {
            startTap()
            if tap != nil { scheduleRestore(after: 0.5) }
        } else if !wanted, let t = tap {
            CFMachPortInvalidate(t)
            tap = nil
        }
        item.button?.image = NSImage(systemSymbolName: tap != nil ? "lock.fill" : "lock.open", accessibilityDescription: "DockFixo")
    }

    func startTap() {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        let callback: CGEventTapCallBack = { _, type, event, ref in
            Unmanaged<App>.fromOpaque(ref!).takeUnretainedValue().handle(type, event)
            return Unmanaged.passUnretained(event)
        }
        guard let t = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
        tap = t
    }

    func handle(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let t = tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: t, enable: true) }
            return
        }
        guard let target, let p = clamped(event.location, target: target.bounds, displays: displays.map(\.bounds)),
              dockIsAtBottom() else { return }
        event.location = p
        event.setIntegerValueField(.mouseEventDeltaY, value: 0)
        CGWarpMouseCursorPosition(p)
        CGAssociateMouseAndMouseCursorPosition(1)  // cancels the short input freeze that follows a warp
    }

    @objc func screensChanged() {
        displays = currentDisplays()
        scheduleRestore(after: 3)  // the Dock takes a moment to settle after wake / hot-plug
    }

    func scheduleRestore(after delay: Double) {
        pendingRestore?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.restoreDock() }
        pendingRestore = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Brings the Dock to the target the way a person does: pushing the cursor against the bottom edge.
    @objc func restoreDock() {
        guard !moving, tap != nil, dockIsAtBottom(), let target, let now = dockDisplay(displays), now.uuid != target.uuid,
              NSEvent.pressedMouseButtons == 0,
              let spot = dockTrigger(target.bounds, displays: displays.map(\.bounds)),
              let origin = CGEvent(source: nil)?.location else { return }
        moving = true
        CGWarpMouseCursorPosition(CGPoint(x: spot.x, y: spot.y - 30))
        push(step: 0, spot: spot, origin: origin, target: target)
    }

    func push(step: Int, spot: CGPoint, origin: CGPoint, target: Display) {
        if step >= 60 || (step % 10 == 9 && dockDisplay(displays)?.uuid == target.uuid) {
            CGWarpMouseCursorPosition(origin)
            CGAssociateMouseAndMouseCursorPosition(1)
            moving = false
            return
        }
        let p = CGPoint(x: spot.x, y: min(spot.y, spot.y - 30 + CGFloat(step) * 6))
        let e = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)
        e?.setIntegerValueField(.mouseEventDeltaY, value: 10)
        e?.post(tap: .cghidEventTap)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { self.push(step: step + 1, spot: spot, origin: origin, target: target) }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector?, on: Bool = false, info: Any? = nil) {
            let i = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            i.target = self
            i.state = on ? .on : .off
            i.representedObject = info
        }
        if !AXIsProcessTrusted() { add("⚠️ Permitir em Acessibilidade…", #selector(openSettings)) }
        if !dockIsAtBottom() { add("⚠️ Só funciona com a Dock na parte inferior", nil) }
        if !NSScreen.screensHaveSeparateSpaces { add("⚠️ Ative \"Telas com Spaces separados\"", nil) }
        add("Travar Dock", #selector(toggleEnabled), on: enabled)
        menu.addItem(.separator())
        for d in displays {
            let ok = dockTrigger(d.bounds, displays: displays.map(\.bounds)) != nil
            add(ok ? d.name : "\(d.name) (borda inferior coberta)", ok ? #selector(pick(_:)) : nil,
                on: d.uuid == prefs.string(forKey: "target"), info: d.uuid)
        }
        if target == nil { add("Monitor escolhido desconectado", nil) }
        menu.addItem(.separator())
        add("Trazer Dock agora", #selector(restoreDock))
        add("Abrir ao iniciar sessão", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add("Sair", #selector(quit))
    }

    @objc func pick(_ sender: NSMenuItem) {
        prefs.set(sender.representedObject as? String, forKey: "target")
        scheduleRestore(after: 0.3)
    }
    @objc func toggleEnabled() { prefs.set(!enabled, forKey: "enabled"); syncTap() }
    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { NSApp.activate(); NSAlert(error: error).runModal() }
    }
    @objc func openSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc func quit() { NSApp.terminate(nil) }
}

if CommandLine.arguments.contains("--selftest") { selfTest(); exit(0) }
if CommandLine.arguments.contains("--status") {
    print("accessibility:", AXIsProcessTrusted(), "dock:", dockDisplay(currentDisplays())?.name ?? "?")
    exit(0)
}
let delegate = App()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
