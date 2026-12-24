// Alat bantu uji: lihat app mana yang di depan dan berapa jendela yang tampil.
import AppKit

let a = CommandLine.arguments
let pid = a.count > 2 ? pid_t(a[2]) ?? 0 : 0
let app = NSRunningApplication(processIdentifier: pid)

func axWindows() -> [AXUIElement] {
    var v: CFTypeRef?
    AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &v)
    return v as? [AXUIElement] ?? []
}

func windows() -> [[String: Any]] {
    let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
    return all.filter {
        $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0 && bounds($0).height > 100
    }
}

func bounds(_ w: [String: Any]) -> CGRect {
    CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary) ?? .zero
}

switch a[1] {
case "front":
    print(NSWorkspace.shared.frontmostApplication?.processIdentifier ?? -1)
case "count":
    print(windows().count)
case "activate":
    print(app?.activate(options: [.activateAllWindows]) ?? false)
case "hide":
    print(app?.hide() ?? false)
case "close":
    print("trusted=\(AXIsProcessTrusted()) windows=\(axWindows().count)")
    for w in axWindows() {
        var b: CFTypeRef?
        AXUIElementCopyAttributeValue(w, kAXCloseButtonAttribute as CFString, &b)
        if let b = b { print("close rc=\(AXUIElementPerformAction(b as! AXUIElement, kAXPressAction as CFString).rawValue)") }
    }
case "click":
    // Klik di dalam jendela, posisi dalam pecahan lebar dan tinggi.
    let b = bounds(windows()[0])
    let p = CGPoint(x: b.minX + b.width * Double(a[3])!, y: b.minY + b.height * Double(a[4])!)
    for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
        usleep(80000)
    }
case "icon":
    let img = NSWorkspace.shared.icon(forFile: a[2])
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 256, pixelsHigh: 256, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    img.draw(in: NSRect(x: 0, y: 0, width: 256, height: 256))
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[3]))
default:
    exit(2)
}
