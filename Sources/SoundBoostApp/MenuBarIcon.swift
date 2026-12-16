import AppKit

/// The menu bar icon: the app icon's five sliders tracing a sound wave, between surround rings.
/// A template image, so macOS tints it for light and dark menu bars; faded when SoundBoost is off.
enum MenuBarIcon {
    static let size = NSSize(width: 22, height: 18)
    static let offAlpha: CGFloat = 0.4
    static let trackAlpha: CGFloat = 0.35

    static let sliderXs: [CGFloat] = [6, 8.5, 11, 13.5, 16]
    static let sliderLevels: [CGFloat] = [7, 10.5, 14, 10.5, 7]
    static let sliderBottom: CGFloat = 3, sliderTop: CGFloat = 15, sliderWidth: CGFloat = 1.5
    static let knobSize = NSSize(width: 3, height: 2)
    static let ringRadius: CGFloat = 9.6, ringWidth: CGFloat = 1.5, ringSweep: CGFloat = 64

    static func image(enabled: Bool) -> NSImage {
        let image = NSImage(size: size, flipped: false) { _ in
            draw(alpha: enabled ? 1 : offAlpha)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "SoundBoost"
        return image
    }

    private static func draw(alpha: CGFloat) {
        let centre = NSPoint(x: size.width / 2, y: size.height / 2)
        for middle in [0, 180] as [CGFloat] {
            let arc = NSBezierPath()
            arc.appendArc(withCenter: centre, radius: ringRadius,
                          startAngle: middle - ringSweep / 2, endAngle: middle + ringSweep / 2)
            arc.lineWidth = ringWidth
            arc.lineCapStyle = .round
            NSColor.black.withAlphaComponent(alpha).setStroke()
            arc.stroke()
        }
        for (x, level) in zip(sliderXs, sliderLevels) {
            bar(x: x, from: sliderBottom, to: sliderTop, alpha: alpha * trackAlpha)
            bar(x: x, from: sliderBottom, to: level, alpha: alpha)
            let knob = NSRect(x: x - knobSize.width / 2, y: level - knobSize.height / 2,
                              width: knobSize.width, height: knobSize.height)
            NSColor.black.withAlphaComponent(alpha).setFill()
            NSBezierPath(roundedRect: knob, xRadius: knobSize.height / 2, yRadius: knobSize.height / 2).fill()
        }
    }

    private static func bar(x: CGFloat, from bottom: CGFloat, to top: CGFloat, alpha: CGFloat) {
        let radius = sliderWidth / 2
        let rect = NSRect(x: x - radius, y: bottom, width: sliderWidth, height: top - bottom)
        NSColor.black.withAlphaComponent(alpha).setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
    }
}
