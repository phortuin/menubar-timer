import AppKit

/// The menu bar image of a running timer: the time left, then an outlined bar
/// as long as the timer's `length` in seconds, filled solid from the left for
/// the `seconds` left and faint for the rest, the time gone. The bar and its
/// solid part are as wide as `barWidth` makes them, so a width means the same
/// time for every timer. On the bar sit the eyes, posed as `eyes`. A template
/// image, so it follows the menu bar's light or dark look.
func progressBar(time: String, left seconds: Int, of length: Int, eyes: EyePose) -> NSImage {
    let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
    let text = NSAttributedString(string: time, attributes: attributes)
    // Room for 00:00, with the time aligned right, so the bar stays in place
    // when 10:00 becomes 9:59. All digits have the same width in this font,
    // so 00:00 is as wide as any time with four digits; a timer of 100
    // minutes or more, after several Add 5 minutes, gets more room.
    let fourDigits = ceil(NSAttributedString(string: "00:00", attributes: attributes).size().width)
    let textWidth = max(fourDigits, ceil(text.size().width))
    // Whole points, so the outline lands on pixel edges on any display.
    let line: CGFloat = 1
    let gap: CGFloat = 2
    let spacing: CGFloat = 4
    // The inside is as wide as the timer is long, in whole points, but never
    // shorter than 5 minutes: the bar of a shorter timer starts partly gone,
    // because a bar narrower than it is high no longer reads as a bar. Around
    // the inside come the gap and the outline.
    let bar = NSSize(width: ceil(barWidth(max(length, 5 * 60))) + 2 * (line + gap), height: 14)
    let size = NSSize(width: textWidth + spacing + bar.width, height: bar.height)
    let image = NSImage(size: size, flipped: false) { bounds in
        // The digits' middle, half their height above the baseline, on the
        // bar's middle.
        let baseline = ((bounds.height - font.capHeight) / 2).rounded()
        text.draw(at: NSPoint(x: textWidth - ceil(text.size().width), y: baseline + font.descender))
        NSColor.black.set()
        let frame = NSRect(x: textWidth + spacing, y: 0, width: bar.width, height: bar.height)
        let outline = frame.insetBy(dx: line / 2, dy: line / 2)
        let border = NSBezierPath(roundedRect: outline, xRadius: outline.height / 2, yRadius: outline.height / 2)
        border.lineWidth = line
        border.stroke()
        let track = frame.insetBy(dx: line + gap, dy: line + gap)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: track, xRadius: track.height / 2, yRadius: track.height / 2).addClip()
        NSColor.black.withAlphaComponent(0.3).set()
        track.fill()
        // A straight edge on the right, so where the time left ends is easy
        // to read.
        var fill = track
        fill.size.width = barWidth(seconds)
        NSColor.black.set()
        fill.fill()
        // The eyes looking down reach past the track into the gap, so they
        // are drawn without its clip.
        NSGraphicsContext.restoreGraphicsState()
        drawEyes(eyes, on: track)
        return true
    }
    image.isTemplate = true
    return image
}

/// Draws the eyes as two pupils on the track of the progress bar: each a hole
/// cut out of the bar inside a solid ring. On the solid part the ring merges
/// with the bar and only the hole shows; on the faint part the ring outlines
/// the hole, so a pupil reads on both, and a pair straddling the end of the
/// solid part keeps one shape.
private func drawEyes(_ eyes: EyePose, on track: NSRect) {
    let ring = 2.6
    let stroke = 0.9
    let hole = ring - stroke / 2
    let apart = 7.5
    let drop = 2.2
    // The pair stays clear of the rounded ends of the track; a bar too short
    // to roam keeps it in the middle.
    let margin = apart / 2 + ring + stroke / 2
    let room = max(track.width - 2 * margin, 0)
    let middle = track.minX + margin + room * eyes.x
    let y = track.midY - drop * eyes.y
    // Closing, the ring flattens and the hole narrows to a slit.
    let ringHeight = ring - 1.4 * eyes.lid
    let holeWidth = hole + 0.25 * eyes.lid
    let holeHeight = hole - 1.75 * eyes.lid
    for x in [middle - apart / 2, middle + apart / 2] {
        let outline = NSBezierPath(ovalIn: NSRect(x: x - ring, y: y - ringHeight, width: 2 * ring, height: 2 * ringHeight))
        outline.lineWidth = stroke
        NSColor.black.set()
        outline.stroke()
        NSGraphicsContext.current?.compositingOperation = .clear
        NSBezierPath(ovalIn: NSRect(x: x - holeWidth, y: y - holeHeight, width: 2 * holeWidth, height: 2 * holeHeight)).fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
    }
}

/// The menu bar image while no timer runs: a solid pill the size of a short
/// progress bar, with the eyes posed as `eyes` cut out of it while the menu is
/// open, or closed eyes (the sleepy face) for nil. A template image, like the
/// bar.
func face(eyes: EyePose?) -> NSImage {
    let image = NSImage(size: NSSize(width: 26, height: 14), flipped: false) { bounds in
        NSColor.black.set()
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
        if let eyes {
            // Where the track sits inside a progress bar's outline and gap.
            drawEyes(eyes, on: bounds.insetBy(dx: 3, dy: 3))
            return true
        }
        NSGraphicsContext.current?.compositingOperation = .clear
        let lids = NSBezierPath()
        for x in [6.3, 15.3] {
            lids.move(to: NSPoint(x: x, y: 7.8))
            lids.curve(to: NSPoint(x: x + 4.4, y: 7.8), controlPoint: NSPoint(x: x + 2.2, y: 4.4))
        }
        lids.lineWidth = 1.6
        lids.lineCapStyle = .round
        lids.stroke()
        return true
    }
    image.isTemplate = true
    return image
}
