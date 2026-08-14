// Renders AppIcon.png (1024x1024): a macOS-style rounded square with a raised
// hand crossed out. Run: swift scripts/makeicon.swift <out.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"

let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
    let inset: CGFloat = 100
    let rect = NSRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)
    let squircle = NSBezierPath(roundedRect: rect, xRadius: 185, yRadius: 185)

    let top = NSColor(calibratedRed: 0.98, green: 0.36, blue: 0.34, alpha: 1)
    let bottom = NSColor(calibratedRed: 0.71, green: 0.11, blue: 0.24, alpha: 1)
    NSGradient(colors: [top, bottom])?.draw(in: squircle, angle: -90)

    NSGraphicsContext.current?.saveGraphicsState()
    squircle.addClip()
    let highlight = NSGradient(colors: [
        NSColor.white.withAlphaComponent(0.28),
        NSColor.white.withAlphaComponent(0.0),
    ])
    highlight?.draw(in: NSRect(x: inset, y: rect.maxY - 220, width: rect.width, height: 220), angle: -90)
    NSGraphicsContext.current?.restoreGraphicsState()

    let config = NSImage.SymbolConfiguration(pointSize: 440, weight: .medium)
    guard let symbol = NSImage(systemSymbolName: "hand.raised.slash.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) else { return false }

    let tinted = NSImage(size: symbol.size, flipped: false) { r in
        symbol.draw(in: r)
        NSColor.white.set()
        r.fill(using: .sourceAtop)
        return true
    }

    let symbolSize = tinted.size
    let scale = min(500 / symbolSize.width, 500 / symbolSize.height)
    let drawSize = NSSize(width: symbolSize.width * scale, height: symbolSize.height * scale)
    let origin = NSPoint(x: (size - drawSize.width) / 2, y: (size - drawSize.height) / 2)

    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowOffset = NSSize(width: 0, height: -8)
    shadow.shadowBlurRadius = 22
    shadow.set()

    tinted.draw(in: NSRect(origin: origin, size: drawSize))
    return true
}

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fputs("failed to render icon\n", stderr)
    exit(1)
}
try png.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
