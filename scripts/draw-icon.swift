// Draws the 1024x1024 SoundBoost app icon to the PNG path given as the first argument.
import AppKit

let size: CGFloat = 1024
let tileInset: CGFloat = 100      // macOS icon grid: 824pt tile inside 1024 canvas
let tileRadius: CGFloat = 185

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func drawTile() {
    let rect = NSRect(x: tileInset, y: tileInset, width: size - 2 * tileInset, height: size - 2 * tileInset)
    let tile = NSBezierPath(roundedRect: rect, xRadius: tileRadius, yRadius: tileRadius)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000000, 0.35)
    shadow.shadowBlurRadius = 24
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    color(0x0C4A6E).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0x14B8A6), ending: color(0x1E3A8A))?.draw(in: tile, angle: -70)
}

/// Speaker: a box plus a flared cone, pointing right.
func drawSpeaker() {
    let speaker = NSBezierPath()
    speaker.move(to: NSPoint(x: 250, y: 510))
    speaker.line(to: NSPoint(x: 340, y: 510))
    speaker.line(to: NSPoint(x: 470, y: 400))
    speaker.line(to: NSPoint(x: 470, y: 840))
    speaker.line(to: NSPoint(x: 340, y: 730))
    speaker.line(to: NSPoint(x: 250, y: 730))
    speaker.close()
    speaker.lineJoinStyle = .round
    color(0xFFFFFF).setFill()
    speaker.fill()
    color(0xFFFFFF).setStroke()
    speaker.lineWidth = 36
    speaker.stroke()
}

/// Three sound waves, growing outward, in warm "boost" colours.
func drawWaves() {
    let centre = NSPoint(x: 470, y: 620)
    let waves: [(CGFloat, UInt32)] = [(110, 0xFDE68A), (200, 0xFBBF24), (290, 0xF59E0B)]
    for (radius, hex) in waves {
        let arc = NSBezierPath()
        arc.appendArc(withCenter: centre, radius: radius, startAngle: -42, endAngle: 42)
        arc.lineWidth = 46
        arc.lineCapStyle = .round
        color(hex).setStroke()
        arc.stroke()
    }
}

/// A small equalizer along the bottom of the tile.
func drawEqualizer() {
    let heights: [CGFloat] = [70, 120, 90, 150, 110, 80, 130]
    let barWidth: CGFloat = 46, gap: CGFloat = 28
    let total = CGFloat(heights.count) * barWidth + CGFloat(heights.count - 1) * gap
    var x = (size - total) / 2
    for height in heights {
        let bar = NSBezierPath(roundedRect: NSRect(x: x, y: 190, width: barWidth, height: height), xRadius: 16, yRadius: 16)
        color(0xFFFFFF, 0.55).setFill()
        bar.fill()
        x += barWidth + gap
    }
}

guard CommandLine.arguments.count > 1 else {
    FileHandle.standardError.write(Data("usage: draw-icon.swift <output.png>\n".utf8))
    exit(1)
}
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
drawTile()
drawEqualizer()
drawSpeaker()
drawWaves()
NSGraphicsContext.restoreGraphicsState()
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
