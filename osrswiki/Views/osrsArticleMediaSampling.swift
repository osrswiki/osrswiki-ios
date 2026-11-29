import CoreGraphics
import QuartzCore
import UIKit

enum osrsArticleMediaSampling {
    static func apply(to layer: CALayer) {
        layer.magnificationFilter = .nearest
        layer.minificationFilter = .linear
    }

    static func isUpscaling(source: CGSize, destination: CGSize) -> Bool {
        source.width > 0 &&
            source.height > 0 &&
            (destination.width > source.width + 0.5 || destination.height > source.height + 0.5)
    }
}
