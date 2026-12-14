// Run from the project root using swift Tools/Icon.swift
import AppKit

let folder = URL(fileURLWithPath: "App/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [r, g, b, a])!
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let n = size * scale
        let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: CGFloat(n) / 1024, y: CGFloat(n) / 1024)
        let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                          cornerWidth: 188, cornerHeight: 188, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: .init(width: 0, height: -CGFloat(n)*0.024), blur: CGFloat(n)*0.043, color: rgb(0,0.08,0.32,0.35))
        ctx.addPath(tile)
        ctx.setFillColor(rgb(0.06,0.33,0.93))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(tile)
        ctx.clip()
        let gradient = CGGradient(colorsSpace: space, colors: [rgb(0.12,0.86,0.96), rgb(0.03,0.43,0.98), rgb(0.1,0.12,0.68)] as CFArray, locations: [0,0.5,1])!
        ctx.drawLinearGradient(gradient, start: .init(x: 200,y: 952), end: .init(x: 744,y: 60), options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
        ctx.addPath(tile)
        ctx.setStrokeColor(rgb(1,1,1,0.32))
        ctx.setLineWidth(16)
        ctx.strokePath()
        ctx.translateBy(x: 512, y: 512)
        ctx.setLineWidth(n < 64 ? 36 : 24)
        ctx.setStrokeColor(rgb(0.72,1,1))
        ctx.strokeEllipse(in: .init(x: -164, y: -164, width: 328, height: 328))
        ctx.strokeEllipse(in: .init(x: -74, y: -164, width: 148, height: 328))
        ctx.strokeLineSegments(between: [.init(x: -164,y: 0), .init(x: 164,y: 0)])
        ctx.setLineWidth(64)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.rotate(by: -.pi / 9)
        for color in [rgb(1,1,1), rgb(0.44,1,0.92)] {
            ctx.setStrokeColor(color)
            ctx.addArc(center: .zero, radius: 275, startAngle: .pi * 0.91, endAngle: 0, clockwise: true)
            ctx.strokePath()
            ctx.move(to: .init(x: 189,y: 69))
            ctx.addLine(to: .init(x: 275,y: -17))
            ctx.addLine(to: .init(x: 354,y: 69))
            ctx.strokePath()
            ctx.rotate(by: .pi)
        }
        let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
        let suffix = scale == 2 ? "@2x" : ""
        try png.write(to: folder.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
    }
}
