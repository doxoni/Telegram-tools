import Foundation
import CoreGraphics
import ImageIO

func checkImage(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) throws -> Double? {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
    defer { try? FileManager.default.removeItem(at: url) }
    guard let context = CGContext(data: nil, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 32 * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fatalError() }
    context.setFillColor(red: red, green: green, blue: blue, alpha: alpha)
    context.fill(CGRect(x: 0, y: 0, width: 32, height: 32))
    guard let image = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { fatalError() }
    CGImageDestinationAddImage(destination, image, nil)
    precondition(CGImageDestinationFinalize(destination))
    return GiftThumbnailLuminance.read(path: url.path)
}
let white = try checkImage(red: 1, green: 1, blue: 1, alpha: 1)
let black = try checkImage(red: 0, green: 0, blue: 0, alpha: 1)
let transparent = try checkImage(red: 1, green: 1, blue: 1, alpha: 0)
let translucentWhite = try checkImage(red: 1, green: 1, blue: 1, alpha: 0.5)
precondition(GiftTone.light.matches(white))
precondition(GiftTone.dark.matches(black))
precondition(transparent == nil)
precondition(GiftTone.light.matches(translucentWhite))
precondition(GiftThumbnailLuminance.read(path: "/nonexistent-gift-thumbnail") == nil)
print("Thumbnail luminance tests passed")
