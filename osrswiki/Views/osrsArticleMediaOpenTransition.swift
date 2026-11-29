import CoreGraphics
import UIKit

enum osrsArticleMediaOpenTransition {
    static let minimumRectSide: CGFloat = 8
    static let minimumHeroScale: CGFloat = 0.02
    static let maximumHeroScale: CGFloat = 1.0

    struct Hero {
        let source: CGRect
        let destination: CGRect
        let scale: CGFloat
    }

    static func hero(from source: CGRect, to destination: CGRect) -> Hero? {
        guard source.width >= minimumRectSide,
              source.height >= minimumRectSide,
              destination.width >= minimumRectSide,
              destination.height >= minimumRectSide
        else {
            return nil
        }
        let scale = min(source.width / destination.width, source.height / destination.height)
        guard scale > minimumHeroScale, scale <= maximumHeroScale else {
            return nil
        }
        return Hero(source: source, destination: destination, scale: scale)
    }
}
