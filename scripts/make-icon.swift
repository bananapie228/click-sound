// Draws the app icon: an ivory keycap on ink blue, its outline echoing outward like sound.
// Usage: swift scripts/make-icon.swift AppIcon.iconset && iconutil -c icns AppIcon.iconset
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func fill(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, top: CGColor, bottom: CGColor) {
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()
    let gradient = CGGradient(colorsSpace: nil, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [])
    ctx.restoreGState()
}

/// Draws in a 1024×1024 space (origin bottom-left), following the macOS icon grid.
func draw(_ ctx: CGContext) {
    // Background tile with the system-like drop shadow.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.35))
    ctx.addPath(CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil))
    ctx.setFillColor(color(0x1B2350))
    ctx.fillPath()
    ctx.restoreGState()
    fill(ctx, tile, radius: 185, top: color(0x2B3A8C), bottom: color(0x161C45))

    // Sound: the keycap outline repeated outward, fading.
    let center = CGPoint(x: 512, y: 488)
    for (grow, width, alpha) in [(62.0, 20.0, 0.6), (150.0, 14.0, 0.22)] as [(CGFloat, CGFloat, CGFloat)] {
        let r = CGRect(x: center.x - 200 - grow, y: center.y - 190 - grow, width: 400 + 2 * grow, height: 380 + 2 * grow)
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: 80 + grow * 0.6, cornerHeight: 80 + grow * 0.6, transform: nil))
        ctx.setStrokeColor(color(0x9DB0FF, alpha))
        ctx.setLineWidth(width)
        ctx.strokePath()
    }

    // Keycap: body (sides) with a soft shadow, then the lighter top face, raised toward the top edge.
    let body = CGRect(x: center.x - 200, y: center.y - 190, width: 400, height: 380)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 30, color: color(0x05081C, 0.6))
    ctx.addPath(CGPath(roundedRect: body, cornerWidth: 80, cornerHeight: 80, transform: nil))
    ctx.setFillColor(color(0xD9CDB5))
    ctx.fillPath()
    ctx.restoreGState()
    fill(ctx, body, radius: 80, top: color(0xE6DCC8), bottom: color(0xC2B394))

    let face = CGRect(x: body.minX + 48, y: body.minY + 96, width: body.width - 96, height: body.height - 122)
    fill(ctx, face, radius: 56, top: color(0xFFFBF2), bottom: color(0xEFE6D4))
    // Dished top: a faint darker hollow toward the bottom of the face.
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: face, cornerWidth: 56, cornerHeight: 56, transform: nil))
    ctx.clip()
    let dish = CGGradient(colorsSpace: nil, colors: [color(0xBFAE8E, 0.0), color(0xBFAE8E, 0.28)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(dish, startCenter: CGPoint(x: face.midX, y: face.midY + 30), startRadius: 40,
                           endCenter: CGPoint(x: face.midX, y: face.midY + 30), endRadius: 230, options: [])
    ctx.restoreGState()
}

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
        ctx.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
        draw(ctx)
        let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
        try rep.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
    }
}
