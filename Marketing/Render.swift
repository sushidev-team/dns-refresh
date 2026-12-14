import AppKit
import SwiftUI

struct Page: Decodable {
    let ui: [String:String]
    let headline, second, subtitle: String
}

@main
struct Render {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let input = try Data(contentsOf: URL(fileURLWithPath: "build/listing/artwork.json"))
        let pages = try JSONDecoder().decode([String:Page].self, from: input)
        let selected = CommandLine.arguments.dropFirst()
        for (locale, page) in pages.sorted(by: { $0.key < $1.key }) where selected.isEmpty || selected.contains(locale) {
            for index in 1...2 {
                try render(locale, page, index)
            }
        }
    }

    @MainActor static func render(_ locale: String, _ page: Page, _ index: Int) throws {
        let first = index == 1
        let model = Lookup()
        model.type = first ? .A : .MX
        model.input = "example.org"
        model.compare = true
        model.query = DNSQuery(model.input, type: model.type, compare: true)
        let answers = first ? ["192.0.2.42"] : ["10 mx1.example.org.", "20 mx2.example.org."]
        if first { model.replies[.mac] = Reply(records: answers) }
        model.replies[.cloudflare] = Reply(records: answers, ttl: 242)
        model.replies[.google] = Reply(records: answers, ttl: 285)
        let dash = Dashboard(model: model, translations: page.ui)
            .environment(\.locale, Locale(identifier: locale))
            .environment(\.colorScheme, first ? .light : .dark)
        let view = NSHostingView(rootView: dash)
        view.appearance = NSAppearance(named: first ? .aqua : .darkAqua)
        view.frame = NSRect(x: 0,y: 0,width: 600,height: 494)
        let window = NSWindow(contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.layoutIfNeeded()
        view.layoutSubtreeIfNeeded()
        let capture = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1800, pixelsHigh: 1482,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)!
        capture.size = view.frame.size
        view.cacheDisplay(in: view.bounds, to: capture)
        let g = CGContext(data: nil, width: 2880, height: 1800, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: false)
        g.scaleBy(x: 2,y: 2)
        func rgb(_ hex: Int) -> NSColor {
            NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                    blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        let ink = first ? NSColor.white : rgb(0x08235A)
        let accent = first ? rgb(0x71F1E0) : rgb(0x004AC8)
        NSGradient(starting: rgb(first ? 0x081D4E : 0xC5F6F4), ending: rgb(first ? 0x075BD8 : 0xE2EAFF))!
            .draw(in: NSRect(x:0,y:0,width:1440,height:900), angle: 26)
        accent.withAlphaComponent(0.20).setStroke()
        for radius in stride(from: 412, through: 860, by: 42) {
            let r = CGFloat(radius)
            NSBezierPath(ovalIn: NSRect(x: 1150-r, y: 138-r, width: r*2, height: r*2)).stroke()
        }
        let rect = NSRect(x: 610,y: 450-494*0.63,width: 756,height: 494*1.26)
        let panel = NSBezierPath(roundedRect: rect, xRadius: 28,yRadius: 28)
        g.saveGState()
        g.setShadow(offset: .init(width:0,height:-26),blur: 60,color: rgb(0x00183B).withAlphaComponent(0.32).cgColor)
        ink.setFill()
        panel.fill()
        g.restoreGState()
        g.saveGState()
        panel.addClip()
        capture.draw(in: rect)
        g.restoreGState()
        func label(_ text: String, x: CGFloat, top: CGFloat, width: CGFloat, limit: CGFloat, size: CGFloat,
                   weight: NSFont.Weight, color: NSColor) {
            let str = text as NSString
            let options: NSString.DrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
            for fontSize in stride(from:size, through:16, by:-1) {
                let font = NSFont.systemFont(ofSize: fontSize, weight: weight)
                let style = NSMutableParagraphStyle()
                style.lineBreakMode = .byWordWrapping
                let attrs: [NSAttributedString.Key:Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
                let bounds = str.boundingRect(with: NSSize(width: width,height: 1500),options:options,attributes:attrs)
                let fits = text.split(separator:" ").allSatisfy { ($0.description as NSString).size(withAttributes: attrs).width < width }
                if bounds.height > limit || !fits { continue }
                str.draw(with: .init(x:x,y:top-limit,width:width,height:limit),options:options,attributes:attrs)
                return
            }
            fatalError("Copy overflows in " + locale)
        }
        let logo = NSImage(contentsOfFile:"App/Assets.xcassets/AppIcon.appiconset/icon_256x256.png")!
        logo.draw(in: NSRect(x:68,y:663,width:90,height:90))
        label("DNS Refresh", x:170,top:731,width:360,limit:64,size:33,weight:.semibold,color:ink)
        label(first ? page.headline : page.second, x:76,top:618,width:490,limit:343,size:67,weight:.bold,color:ink)
        label(first ? page.subtitle : "A  AAAA  MX  NS  TXT\nCAA  SRV  CNAME  SOA", x:79,top:237,width:495,limit:126,size:29,weight:.semibold,color:accent)
        NSGraphicsContext.restoreGraphicsState()
        let folder = URL(fileURLWithPath: "Marketing/screenshots").appendingPathComponent(locale)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("0\(index).png")
        let writer = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(writer, g.makeImage()!, nil)
        precondition(CGImageDestinationFinalize(writer))
        window.close()
        print(locale,index)
    }
}
