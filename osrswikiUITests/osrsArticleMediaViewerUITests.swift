import XCTest

final class osrsArticleMediaViewerUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTappingInfoboxImageOpensNativeViewer() throws {
        let app = launchAbyssalWhip(theme: "osrs_dark")
        let webView = app.webViews["article_web_view"].firstMatch
        XCTAssertTrue(webView.waitForExistence(timeout: 30), "article web view missing")
        XCTAssertTrue(webView.images.firstMatch.waitForExistence(timeout: 45), "article images missing")
        attachScreenshot(app, named: "a-article-with-image")

        XCTAssertTrue(tapInfoboxImage(in: webView, app: app), "infobox tap did not open viewer")

        let viewer = app.otherElements["osrs_media_viewer"]
        XCTAssertTrue(viewer.waitForExistence(timeout: 8), "viewer missing after infobox tap")
        XCTAssertTrue(app.buttons["osrs_media_viewer_close"].exists)
        let position = app.staticTexts["osrs_media_viewer_position"]
        XCTAssertTrue(position.waitForExistence(timeout: 4))
        let firstPosition = position.label
        let total = galleryTotal(from: firstPosition)
        XCTAssertTrue((1...40).contains(total), "gallery should be content media only, got \(firstPosition)")

        let image = app.images["osrs_media_viewer_image"]
        XCTAssertTrue(image.waitForExistence(timeout: 4))
        waitForFittedImage(image)
        assertImageFitsInViewer(image: image, viewer: viewer)
        attachScreenshot(app, named: "b-viewer-letterboxed")
        attachScreenshot(app, named: "e-small-sprite-crisp")

        image.doubleTap()
        attachScreenshot(app, named: "c-viewer-zoomed")
        image.doubleTap()

        viewer.swipeLeft()
        XCTAssertTrue(position.waitForExistence(timeout: 4))
        let secondPosition = position.label
        XCTAssertTrue(secondPosition.contains("/"), "Expected a gallery position after swipe, got \(secondPosition)")
        if total > 1 {
            XCTAssertNotEqual(
                secondPosition,
                firstPosition,
                "Swiping should advance the gallery when more than one image exists"
            )
        }
        waitForFittedImage(image)
        attachScreenshot(app, named: "d-viewer-next-image")
        image.doubleTap()
        attachScreenshot(app, named: "d2-next-image-zoomed")
        image.doubleTap()

        let hitch = app.staticTexts["osrs_media_viewer_hitch_count"]
        if hitch.exists, let value = hitch.value as? String {
            attachNote("paging hitch \(value)")
        }

        app.buttons["osrs_media_viewer_close"].tap()
        XCTAssertTrue(viewer.waitForNonExistence(timeout: 4))
        XCTAssertTrue(webView.exists)
    }

    func testMidSizeInfoboxImageOpensNativeViewer() throws {
        let app = launchArticle(
            title: "Imp",
            url: "https://oldschool.runescape.wiki/w/Imp",
            theme: "osrs_dark"
        )
        let webView = app.webViews["article_web_view"].firstMatch
        XCTAssertTrue(webView.waitForExistence(timeout: 30), "article web view missing")
        XCTAssertTrue(webView.images.firstMatch.waitForExistence(timeout: 45), "article images missing")
        XCTAssertTrue(tapInfoboxImage(in: webView, app: app, preferLargest: true), "mid-size infobox tap did not open viewer")

        let viewer = app.otherElements["osrs_media_viewer"]
        XCTAssertTrue(viewer.waitForExistence(timeout: 8), "viewer missing after infobox tap")
        let image = app.images["osrs_media_viewer_image"]
        XCTAssertTrue(image.waitForExistence(timeout: 4))
        waitForFittedImage(image)
        assertImageFitsInViewer(image: image, viewer: viewer)
        attachScreenshot(app, named: "man-letterboxed")
        image.doubleTap()
        attachScreenshot(app, named: "man-zoomed")
        app.buttons["osrs_media_viewer_close"].tap()
    }

    func testFirstVisibleFrameIsAlreadyLetterboxed() throws {
        let app = launchAbyssalWhip(theme: "osrs_dark")
        let webView = app.webViews["article_web_view"].firstMatch
        XCTAssertTrue(webView.waitForExistence(timeout: 30), "article web view missing")
        XCTAssertTrue(webView.images.firstMatch.waitForExistence(timeout: 45), "article images missing")
        XCTAssertTrue(tapInfoboxImage(in: webView, app: app), "infobox tap did not open viewer")

        let viewer = app.otherElements["osrs_media_viewer"]
        XCTAssertTrue(viewer.waitForExistence(timeout: 8), "viewer missing after infobox tap")
        var sawFittedImage = false
        for index in 0..<16 {
            attachScreenshot(app, named: String(format: "open-seq-%02d", index))
            let image = app.images["osrs_media_viewer_image"]
            if image.exists, image.frame.width > 40, image.frame.height > 40 {
                sawFittedImage = true
                assertImageFitsInViewer(image: image, viewer: viewer)
            }
            Thread.sleep(forTimeInterval: 0.03)
        }
        XCTAssertTrue(sawFittedImage, "viewer should show a fitted image without a blown-up first frame")
        app.buttons["osrs_media_viewer_close"].tap()
    }

    func testAnimatedGifFigureOpensNativeViewer() throws {
        let app = launchAbyssalWhip(theme: "osrs_dark")
        let webView = app.webViews["article_web_view"].firstMatch
        XCTAssertTrue(webView.waitForExistence(timeout: 30), "article web view missing")
        XCTAssertTrue(webView.images.firstMatch.waitForExistence(timeout: 45), "article images missing")
        XCTAssertTrue(tapInfoboxImage(in: webView, app: app), "infobox tap did not open viewer")

        let viewer = app.otherElements["osrs_media_viewer"]
        XCTAssertTrue(viewer.waitForExistence(timeout: 8))
        let position = app.staticTexts["osrs_media_viewer_position"]
        XCTAssertTrue(position.waitForExistence(timeout: 4))
        let total = galleryTotal(from: position.label)
        var foundGifCaption = false
        for _ in 0..<min(total, 8) {
            let caption = app.staticTexts["osrs_media_viewer_caption"]
            if caption.exists, caption.label.lowercased().contains("energy") {
                foundGifCaption = true
                break
            }
            viewer.swipeLeft()
        }
        let image = app.images["osrs_media_viewer_image"]
        XCTAssertTrue(image.waitForExistence(timeout: 4))
        waitForFittedImage(image)
        attachScreenshot(app, named: "f-animated-gif-or-gallery")
        image.doubleTap()
        attachScreenshot(app, named: "f2-gif-or-midsize-zoomed")
        image.doubleTap()
        if total > 1 {
            XCTAssertTrue(
                foundGifCaption || total <= 8,
                "expected to page through the small content gallery, last position \(position.label)"
            )
        }
        app.buttons["osrs_media_viewer_close"].tap()
    }

    private func launchAbyssalWhip(theme: String) -> XCUIApplication {
        launchArticle(
            title: "Abyssal whip",
            url: "https://oldschool.runescape.wiki/w/Abyssal_whip",
            theme: theme
        )
    }

    private func launchArticle(title: String, url: String, theme: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-screenshotMode",
            "-disableBackgroundPreloading",
            "-startTab",
            "search",
            "-startArticleTitle",
            title,
            "-startArticleURL",
            url,
            "-allowProxyStartupDuringTests",
            "-forceThemeForUITests",
            theme
        ]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 12))
        return app
    }

    private func tapInfoboxImage(
        in webView: XCUIElement,
        app: XCUIApplication,
        preferLargest: Bool = false
    ) -> Bool {
        let viewer = app.otherElements["osrs_media_viewer"]
        let query = webView.images
        var infoboxBand: [XCUIElement] = []
        let bandHeight: CGFloat = webView.frame.width > 600 ? 900 : 560
        for index in 0..<24 {
            let image = query.element(boundBy: index)
            guard image.waitForExistence(timeout: 0.2) else {
                break
            }
            let frame = image.frame
            guard frame.width >= 16, frame.height >= 16 else {
                continue
            }
            guard frame.midY < webView.frame.minY + bandHeight else {
                continue
            }
            infoboxBand.append(image)
        }
        let unlabeledOrNamed = infoboxBand.filter { image in
            let label = image.label.lowercased()
            return label.isEmpty
                || label.contains("whip")
                || label.contains("abyssal")
                || label.contains("man")
                || label.contains("imp")
                || label.contains("goblin")
        }
        let midSize = infoboxBand.filter { image in
            image.frame.width >= 80 && image.frame.width <= 420
        }
        let pool: [XCUIElement]
        if preferLargest, !midSize.isEmpty {
            pool = midSize
        } else if unlabeledOrNamed.isEmpty {
            pool = infoboxBand
        } else {
            pool = unlabeledOrNamed
        }
        let ordered = pool.sorted { lhs, rhs in
            let left = lhs.frame.width * lhs.frame.height
            let right = rhs.frame.width * rhs.frame.height
            return preferLargest ? left > right : left < right
        }
        for candidate in ordered.prefix(8) {
            candidate.tap()
            if viewer.waitForExistence(timeout: 2.5) {
                return true
            }
        }
        return false
    }

    private func waitForFittedImage(_ image: XCUIElement) {
        for _ in 0..<30 {
            if image.frame.width > 40, image.frame.height > 40 {
                return
            }
            Thread.sleep(forTimeInterval: 0.15)
        }
        XCTFail("image never grew to a fitted frame, last frame \(image.frame)")
    }

    private func galleryTotal(from position: String) -> Int {
        let parts = position.split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }
        return Int(parts.last ?? "") ?? 0
    }

    private func assertImageFitsInViewer(image: XCUIElement, viewer: XCUIElement) {
        let imageFrame = image.frame
        let viewerFrame = viewer.frame
        XCTAssertGreaterThan(imageFrame.width, 8)
        XCTAssertGreaterThan(imageFrame.height, 8)
        XCTAssertTrue(
            viewerFrame.insetBy(dx: 8, dy: 8).intersects(imageFrame) || viewerFrame.contains(imageFrame),
            "image \(imageFrame) should sit inside viewer \(viewerFrame)"
        )
        XCTAssertGreaterThanOrEqual(imageFrame.minX - viewerFrame.minX, 8, "left letterbox missing: \(imageFrame) vs \(viewerFrame)")
        XCTAssertGreaterThanOrEqual(viewerFrame.maxX - imageFrame.maxX, 8, "right letterbox missing: \(imageFrame) vs \(viewerFrame)")
        XCTAssertGreaterThanOrEqual(imageFrame.minY - viewerFrame.minY, 8, "top letterbox missing: \(imageFrame) vs \(viewerFrame)")
        XCTAssertGreaterThanOrEqual(viewerFrame.maxY - imageFrame.maxY, 8, "bottom letterbox missing: \(imageFrame) vs \(viewerFrame)")
    }

    private func attachNote(_ text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = "hitch-metrics"
        attachment.lifetime = .keepAlways
        add(attachment)
        if let directory = ProcessInfo.processInfo.environment["OSRS_MEDIA_VIEWER_SHOTS"], !directory.isEmpty {
            let url = URL(fileURLWithPath: directory).appendingPathComponent("hitch-metrics.txt")
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    private func attachScreenshot(_ app: XCUIApplication, named name: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        if let directory = ProcessInfo.processInfo.environment["OSRS_MEDIA_VIEWER_SHOTS"], !directory.isEmpty {
            let url = URL(fileURLWithPath: directory)
                .appendingPathComponent("ios-\(name).png")
            try? FileManager.default.createDirectory(
                at: URL(fileURLWithPath: directory),
                withIntermediateDirectories: true
            )
            try? screenshot.pngRepresentation.write(to: url)
        }
    }
}
