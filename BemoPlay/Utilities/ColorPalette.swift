import CoreGraphics
import Foundation
import UIKit

/// Pulls a usable accent colour out of artwork so the player can glow with the album.
enum ColorPalette {
    static func dominantColor(from data: Data) -> (red: Double, green: Double, blue: Double)? {
        guard let image = UIImage(data: data), let cgImage = image.cgImage else { return nil }
        let width = 8
        let height = 8
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var r = 0.0, g = 0.0, b = 0.0, weight = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let alpha = Double(pixels[index + 3]) / 255.0
            guard alpha > 0.1 else { continue }
            let rr = Double(pixels[index]) / 255.0
            let gg = Double(pixels[index + 1]) / 255.0
            let bb = Double(pixels[index + 2]) / 255.0
            // Favour saturated pixels so a grey sleeve does not wash out the glow.
            let maxC = max(rr, gg, bb)
            let minC = min(rr, gg, bb)
            let saturation = maxC <= 0 ? 0 : (maxC - minC) / maxC
            let w = 0.15 + saturation
            r += rr * w
            g += gg * w
            b += bb * w
            weight += w
        }
        guard weight > 0 else { return nil }
        return (r / weight, g / weight, b / weight)
    }
}
