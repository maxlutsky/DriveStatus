import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Apple's macOS icon grid puts an 824x824 rounded rect inside a 1024x1024
// canvas. Artwork exported full-bleed for iOS has to be inset to match, or the
// app sits visibly larger than every neighbour in the Dock.
let macOSIconScale = 824.0 / 1024.0

let sourcePath = CommandLine.arguments[1]
let outputDirectory = CommandLine.arguments[2]
let inset = CommandLine.arguments.count > 3 ? Double(CommandLine.arguments[3])! : macOSIconScale

guard
    let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: sourcePath) as CFURL, nil),
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
else {
    fatalError("could not read \(sourcePath)")
}

let targets: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

let colorSpace = CGColorSpaceCreateDeviceRGB()

for target in targets {
    guard let context = CGContext(
        data: nil,
        width: target.pixels,
        height: target.pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("could not create context for \(target.name)")
    }

    context.interpolationQuality = .high
    context.clear(CGRect(x: 0, y: 0, width: target.pixels, height: target.pixels))

    let artwork = (Double(target.pixels) * inset).rounded()
    let origin = ((Double(target.pixels) - artwork) / 2).rounded()
    context.draw(image, in: CGRect(x: origin, y: origin, width: artwork, height: artwork))

    guard
        let rendered = context.makeImage(),
        let destination = CGImageDestinationCreateWithURL(
            URL(fileURLWithPath: outputDirectory).appendingPathComponent(target.name) as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        )
    else {
        fatalError("could not write \(target.name)")
    }

    CGImageDestinationAddImage(destination, rendered, nil)
    guard CGImageDestinationFinalize(destination) else {
        fatalError("could not finalise \(target.name)")
    }
    print("\(target.name)\t\(target.pixels)x\(target.pixels)\tartwork \(Int(artwork))px")
}
