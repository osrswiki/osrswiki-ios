import CoreGraphics
import UIKit

enum osrsArticleMediaPixelArt {
    static func checkerboard(size: Int = 2) -> UIImage {
        let colors: [[UInt8]] = [
            [255, 0, 0, 255],
            [0, 0, 255, 255],
            [0, 255, 0, 255],
            [255, 255, 255, 255]
        ]
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        for y in 0..<size {
            for x in 0..<size {
                let color = colors[(y * size + x) % colors.count]
                let index = (y * size + x) * 4
                pixels[index] = color[0]
                pixels[index + 1] = color[1]
                pixels[index + 2] = color[2]
                pixels[index + 3] = color[3]
            }
        }
        return image(from: pixels, width: size, height: size)
    }

    static func render(_ image: UIImage, to destSize: CGSize, nearestNeighbor: Bool) -> UIImage {
        let destWidth = max(Int(destSize.width.rounded()), 1)
        let destHeight = max(Int(destSize.height.rounded()), 1)
        guard nearestNeighbor, let source = rgbaPixels(of: image) else {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = true
            let renderer = UIGraphicsImageRenderer(size: destSize, format: format)
            return renderer.image { rendererContext in
                rendererContext.cgContext.interpolationQuality = nearestNeighbor ? .none : .high
                image.draw(in: CGRect(origin: .zero, size: destSize))
            }
        }
        var dest = [UInt8](repeating: 0, count: destWidth * destHeight * 4)
        for y in 0..<destHeight {
            let sourceY = (y * source.height) / destHeight
            for x in 0..<destWidth {
                let sourceX = (x * source.width) / destWidth
                let sourceIndex = (sourceY * source.width + sourceX) * 4
                let destIndex = (y * destWidth + x) * 4
                dest[destIndex] = source.pixels[sourceIndex]
                dest[destIndex + 1] = source.pixels[sourceIndex + 1]
                dest[destIndex + 2] = source.pixels[sourceIndex + 2]
                dest[destIndex + 3] = source.pixels[sourceIndex + 3]
            }
        }
        return self.image(from: dest, width: destWidth, height: destHeight)
    }

    static func snapshot(_ view: UIView, scale: CGFloat = 1) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(bounds: view.bounds, format: format)
        return renderer.image { rendererContext in
            view.layer.render(in: rendererContext.cgContext)
        }
    }

    static func adjacentPixelsInsideTexel(
        in image: UIImage,
        sourceWidth: Int,
        sourceHeight: Int,
        texelX: Int,
        texelY: Int
    ) -> (UInt32, UInt32) {
        let destWidth = Int(image.size.width * image.scale)
        let destHeight = Int(image.size.height * image.scale)
        let scaleX = CGFloat(destWidth) / CGFloat(sourceWidth)
        let scaleY = CGFloat(destHeight) / CGFloat(sourceHeight)
        precondition(scaleX >= 3 && scaleY >= 3, "need at least 3 destination pixels per source texel")
        let x1 = Int(CGFloat(texelX) * scaleX + 1)
        let x2 = Int(CGFloat(texelX + 1) * scaleX - 2)
        let y = Int(CGFloat(texelY) * scaleY + scaleY / 2)
        return (pixel(in: image, x: x1, y: y), pixel(in: image, x: x2, y: y))
    }

    static func pixel(in image: UIImage, x: Int, y: Int) -> UInt32 {
        guard let buffer = rgbaPixels(of: image) else {
            return 0
        }
        let index = (y * buffer.width + x) * 4
        let red = UInt32(buffer.pixels[index])
        let green = UInt32(buffer.pixels[index + 1])
        let blue = UInt32(buffer.pixels[index + 2])
        let alpha = UInt32(buffer.pixels[index + 3])
        return (alpha << 24) | (red << 16) | (green << 8) | blue
    }

    private struct RGBABuffer {
        let pixels: [UInt8]
        let width: Int
        let height: Int
    }

    private static func rgbaPixels(of image: UIImage) -> RGBABuffer? {
        guard let cgImage = image.cgImage else {
            return nil
        }
        let width = cgImage.width
        let height = cgImage.height
        let count = width * height * 4
        let pointer = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        pointer.initialize(repeating: 0, count: count)
        defer {
            pointer.deinitialize(count: count)
            pointer.deallocate()
        }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: pointer,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        let pixels = Array(UnsafeBufferPointer(start: pointer, count: count))
        return RGBABuffer(pixels: pixels, width: width, height: height)
    }

    private static func image(from pixels: [UInt8], width: Int, height: Int) -> UIImage {
        let data = Data(pixels)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard
            let provider = CGDataProvider(data: data as CFData),
            let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        else {
            return UIImage()
        }
        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }
}
