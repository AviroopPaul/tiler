// Draws the Tiler app icon (1024px master) and writes Resources/AppIcon.icns.
// Run: swift scripts/make-icon.swift
import AppKit

let S: CGFloat = 1024
let img = NSImage(size: NSSize(width: S, height: S))
img.lockFocus()
let ctx = NSGraphicsContext.current!.cgContext

// macOS icon grid: 824px squircle centered, soft drop shadow.
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let squircle = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
ctx.addPath(squircle); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
ctx.restoreGState()

func gradient(_ a: NSColor, _ b: NSColor, in rect: CGRect, path: CGPath) {
    ctx.saveGState()
    ctx.addPath(path); ctx.clip()
    let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [a.cgColor, b.cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
    ctx.restoreGState()
}

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

// Background: charcoal to near-black, with a faint top sheen.
gradient(rgb(0x2B2522), rgb(0x0E0C0B), in: body, path: squircle)
ctx.saveGState()
ctx.addPath(squircle); ctx.clip()
let sheen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                       colors: [NSColor.white.withAlphaComponent(0.10).cgColor, NSColor.white.withAlphaComponent(0).cgColor] as CFArray,
                       locations: [0, 1])!
ctx.drawLinearGradient(sheen, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.midY), options: [])
ctx.restoreGState()

// Tiles: left half (orange), two right quarters (cream, the lower one dimmer).
let pad: CGFloat = 150, gap: CGFloat = 34, r: CGFloat = 54
let area = body.insetBy(dx: pad, dy: pad)
let colW = (area.width - gap) / 2, rowH = (area.height - gap) / 2
let left = CGRect(x: area.minX, y: area.minY, width: colW, height: area.height)
let topRight = CGRect(x: area.minX + colW + gap, y: area.minY + rowH + gap, width: colW, height: rowH)
let botRight = CGRect(x: area.minX + colW + gap, y: area.minY, width: colW, height: rowH)

func tile(_ rect: CGRect, _ a: NSColor, _ b: NSColor) {
    let p = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: NSColor.black.withAlphaComponent(0.45).cgColor)
    ctx.addPath(p); ctx.setFillColor(a.cgColor); ctx.fillPath()
    ctx.restoreGState()
    gradient(a, b, in: rect, path: p)
}
tile(left, rgb(0xFFA25C), rgb(0xF0601E))
tile(topRight, rgb(0xFFF6EC), rgb(0xF3DFC9))
tile(botRight, rgb(0xFFF6EC, 0.55), rgb(0xF3DFC9, 0.40))

img.unlockFocus()

// Write the iconset at every size iconutil expects, then build the .icns.
let fm = FileManager.default
let set = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build/AppIcon.iconset")
try? fm.removeItem(at: set)
try! fm.createDirectory(at: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        img.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
        NSGraphicsContext.restoreGraphicsState()
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try! rep.representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
    }
}
