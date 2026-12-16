// Draws the 1024x1024 SoundBoost app icon to the PNG path given as the first argument:
// five EQ sliders whose levels trace a sound wave, between surround-sound rings.
import AppKit

let size: CGFloat = 1024
let tileInset: CGFloat = 100      // macOS icon grid: 824pt tile inside 1024 canvas
let tileRadius: CGFloat = 185
let tileRect = NSRect(x: tileInset, y: tileInset, width: size - 2 * tileInset, height: size - 2 * tileInset)
let neon: [UInt32] = [0x22D3EE, 0xA78BFA, 0xF472B6]   // bottom to top

let sliderLevels: [CGFloat] = [430, 560, 690, 560, 430]
let sliderWidth: CGFloat = 30, sliderGap: CGFloat = 58
let sliderBottom: CGFloat = 290, sliderHeight: CGFloat = 444
let knobWidth: CGFloat = 84, knobHeight: CGFloat = 44
let ringRadii: [(radius: CGFloat, alpha: CGFloat)] = [(350, 0.22), (298, 0.42)]
let ringWidth: CGFloat = 26, ringSweep: CGFloat = 60

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func withShadow(alpha: CGFloat, blur: CGFloat, offset: CGFloat, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000000, alpha)
    shadow.shadowBlurRadius = blur
    shadow.shadowOffset = NSSize(width: 0, height: -offset)
    shadow.set()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

func drawTile() {
    let tile = NSBezierPath(roundedRect: tileRect, xRadius: tileRadius, yRadius: tileRadius)
    withShadow(alpha: 0.35, blur: 24, offset: 10) { color(0x0B0A1F).setFill(); tile.fill() }
    NSGradient(starting: color(0x0F766E), ending: color(0x0B0A1F))?.draw(in: tile, angle: -90)
}

/// Surround rings: two arcs left and right of the centre.
func drawRings() {
    let centre = NSPoint(x: size / 2, y: size / 2)
    for ring in ringRadii {
        for middle in [0, 180] as [CGFloat] {
            let arc = NSBezierPath()
            arc.appendArc(withCenter: centre, radius: ring.radius,
                          startAngle: middle - ringSweep / 2, endAngle: middle + ringSweep / 2)
            arc.lineWidth = ringWidth
            arc.lineCapStyle = .round
            color(0xF0ABFC, ring.alpha).setStroke()
            arc.stroke()
        }
    }
}

func drawSlider(x: CGFloat, level: CGFloat) {
    let radius = sliderWidth / 2
    let track = NSRect(x: x, y: sliderBottom, width: sliderWidth, height: sliderHeight)
    color(0xFFFFFF, 0.18).setFill()
    NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius).fill()

    let fill = NSBezierPath(roundedRect: NSRect(x: x, y: sliderBottom, width: sliderWidth, height: level - sliderBottom),
                            xRadius: radius, yRadius: radius)
    NSGraphicsContext.saveGraphicsState()
    fill.addClip()
    NSGradient(colors: neon.map { color($0) })?.draw(in: tileRect, angle: 90)
    NSGraphicsContext.restoreGraphicsState()

    let knob = NSBezierPath(roundedRect: NSRect(x: x + radius - knobWidth / 2, y: level - knobHeight / 2,
                                                width: knobWidth, height: knobHeight),
                            xRadius: knobHeight / 2, yRadius: knobHeight / 2)
    withShadow(alpha: 0.4, blur: 12, offset: 4) { color(0xFFFFFF).setFill(); knob.fill() }
}

func drawSliders() {
    let count = CGFloat(sliderLevels.count)
    var x = (size - (count * sliderWidth + (count - 1) * sliderGap)) / 2
    for level in sliderLevels {
        drawSlider(x: x, level: level)
        x += sliderWidth + sliderGap
    }
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: draw-icon.swift <output.png>\n".utf8))
    exit(1)
}
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
drawTile()
drawRings()
drawSliders()
NSGraphicsContext.restoreGraphicsState()
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
