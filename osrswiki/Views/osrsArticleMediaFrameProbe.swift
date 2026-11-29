import QuartzCore
import UIKit

final class osrsArticleMediaFrameProbe {
    static let shared = osrsArticleMediaFrameProbe()

    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0
    private(set) var frameCount = 0
    private(set) var hitchCount = 0
    private(set) var maxFrameMs: Double = 0

    var summary: String {
        "frames=\(frameCount) hitches=\(hitchCount) maxMs=\(String(format: "%.1f", maxFrameMs))"
    }

    func start() {
        stop()
        frameCount = 0
        hitchCount = 0
        maxFrameMs = 0
        lastTimestamp = 0
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        lastTimestamp = 0
    }

    @objc private func tick(_ link: CADisplayLink) {
        if lastTimestamp > 0 {
            let deltaMs = (link.timestamp - lastTimestamp) * 1000
            frameCount += 1
            maxFrameMs = max(maxFrameMs, deltaMs)
            if deltaMs > 22 {
                hitchCount += 1
            }
        }
        lastTimestamp = link.timestamp
    }
}
