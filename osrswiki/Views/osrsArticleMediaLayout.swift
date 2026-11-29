import CoreGraphics
import UIKit

enum osrsArticleMediaLayout {
    static let horizontalMargin: CGFloat = 20
    static let topChrome: CGFloat = 56
    static let bottomChrome: CGFloat = 72
    static let pixelArtMaxSide: CGFloat = 128

    static func availableViewport(in bounds: CGRect, safeArea: UIEdgeInsets = .zero) -> CGRect {
        let insets = UIEdgeInsets(
            top: max(safeArea.top, 0) + topChrome,
            left: max(safeArea.left, 0) + horizontalMargin,
            bottom: max(safeArea.bottom, 0) + bottomChrome,
            right: max(safeArea.right, 0) + horizontalMargin
        )
        return bounds.inset(by: insets)
    }

    static func fittedRect(imageSize: CGSize, in bounds: CGRect, safeArea: UIEdgeInsets = .zero) -> CGRect {
        let available = availableViewport(in: bounds, safeArea: safeArea)
        guard imageSize.width > 0, imageSize.height > 0, available.width > 0, available.height > 0 else {
            return .zero
        }
        let scale = min(available.width / imageSize.width, available.height / imageSize.height)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        return CGRect(
            x: available.midX - width / 2,
            y: available.midY - height / 2,
            width: width,
            height: height
        )
    }

    static func restingContentInsets(fitted: CGRect, in bounds: CGRect) -> UIEdgeInsets {
        UIEdgeInsets(
            top: max(fitted.minY - bounds.minY, 0),
            left: max(fitted.minX - bounds.minX, 0),
            bottom: max(bounds.maxY - fitted.maxY, 0),
            right: max(bounds.maxX - fitted.maxX, 0)
        )
    }

    static func usesNearestNeighborUpscaling(imageSize: CGSize, destination: CGSize) -> Bool {
        osrsArticleMediaSampling.isUpscaling(source: imageSize, destination: destination)
    }

    static func pixelSize(of image: UIImage) -> CGSize {
        CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    }
}
