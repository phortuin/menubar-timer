// Renders the app icon: `swift design/icon.swift` from the repo root.
// The progress bar of a running timer: a dark grey outline around the time
// left, dark grey, and the time gone, light grey, on a white tile, on Apple's
// Mac template: an 824 pt rounded tile on a 1024 canvas with a soft shadow.
// The greys and the tile are those of Timekeep's icon (`../timekeep`).
import SwiftUI
import AppKit

let tile: CGFloat = 824
let dark = Color(white: 0.28)
let light = Color(red: 0.81, green: 0.81, blue: 0.80)
let paper = Color(red: 0.96, green: 0.96, blue: 0.95)

struct Icon: View {
    var body: some View {
        // Sizes as shares of the tile, so the drawing scales with it. The
        // outline and the gap inside it are heavier than in the menu bar, so
        // they still show at 16 points.
        let bar = CGSize(width: tile * 0.68, height: tile * 0.36)
        let line = bar.height * 0.11
        let gap = bar.height * 0.11
        let inside = CGSize(width: bar.width - 2 * (line + gap), height: bar.height - 2 * (line + gap))
        ZStack {
            Color.clear
            RoundedRectangle(cornerRadius: tile * 0.225, style: .continuous)
                .fill(paper)
                .frame(width: tile, height: tile)
                .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
            Capsule().strokeBorder(dark, lineWidth: line)
                .frame(width: bar.width, height: bar.height)
            // The time left ends in a straight edge, as in the menu bar.
            HStack(spacing: 0) {
                dark.frame(width: inside.width * 0.6)
                light
            }
            .frame(width: inside.width, height: inside.height)
            .clipShape(Capsule())
        }
        .frame(width: 1024, height: 1024)
    }
}

@MainActor func render(_ view: some View) -> NSBitmapImageRep {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 1
    renderer.isOpaque = false
    return NSBitmapImageRep(data: renderer.nsImage!.tiffRepresentation!)!
}

func write(_ rep: NSBitmapImageRep, to path: String) {
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

MainActor.assumeIsolated {
    let icon = render(Icon())
    let folder = "Assets.xcassets/AppIcon.appiconset"
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let pixels = points * scale
            let resized = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: resized)
            NSGraphicsContext.current?.imageInterpolation = .high
            icon.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
            NSGraphicsContext.restoreGraphicsState()
            write(resized, to: "\(folder)/icon_\(points)x\(points)@\(scale)x.png")
        }
    }
}
