import UIKit
import WebKit
import XCTest
@testable import osrswiki

private final class osrsMediaViewerWKLoader: NSObject, WKNavigationDelegate {
    private let expectation: XCTestExpectation
    init(_ expectation: XCTestExpectation) {
        self.expectation = expectation
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        expectation.fulfill()
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        expectation.fulfill()
    }
}

final class osrsArticleMediaURLResolverTests: XCTestCase {
    func testThumbPathConvertsToOriginalUpload() throws {
        let thumb = try XCTUnwrap(URL(
            string: "https://oldschool.runescape.wiki/images/thumb/8/8a/Abyssal_whip.png/300px-Abyssal_whip.png"
        ))
        let original = osrsArticleMediaURLResolver.originalURL(from: thumb)
        XCTAssertEqual(
            original.absoluteString,
            "https://oldschool.runescape.wiki/images/8/8a/Abyssal_whip.png"
        )
    }

    func testSvgThumbKeepsSvgFilename() throws {
        let thumb = try XCTUnwrap(URL(
            string: "https://oldschool.runescape.wiki/images/thumb/1/1e/Coins_detail.svg/120px-Coins_detail.svg.png"
        ))
        let original = osrsArticleMediaURLResolver.originalURL(from: thumb)
        XCTAssertEqual(
            original.absoluteString,
            "https://oldschool.runescape.wiki/images/1/1e/Coins_detail.svg"
        )
    }

    @MainActor
    func testFileNamespaceRoutesToMediaViewer() throws {
        let fileURL = try XCTUnwrap(URL(string: "https://oldschool.runescape.wiki/w/File:Abyssal_whip_detail.png"))
        let appAsset = try XCTUnwrap(URL(string: "app-assets://localhost/w/File:Blood_Moon.png"))
        XCTAssertEqual(
            ArticleViewModel.articleNavigationDecision(for: fileURL),
            .mediaViewer(fileURL)
        )
        XCTAssertEqual(
            ArticleViewModel.articleNavigationDecision(for: appAsset),
            .mediaViewer(try XCTUnwrap(URL(string: "https://oldschool.runescape.wiki/w/File:Blood_Moon.png")))
        )
    }

    @MainActor
    func testSpecialPagesStayOffTheMediaViewer() throws {
        let httpsSpecial = try XCTUnwrap(URL(string: "https://oldschool.runescape.wiki/w/Special:Random"))
        let appAssetSpecial = try XCTUnwrap(URL(string: "app-assets://localhost/w/Special:Random"))
        XCTAssertEqual(
            ArticleViewModel.articleNavigationDecision(for: httpsSpecial),
            .allow
        )
        XCTAssertEqual(
            ArticleViewModel.articleNavigationDecision(for: appAssetSpecial),
            .external(httpsSpecial)
        )
    }

    @MainActor
    func testAudioFileStaysOffTheMediaViewer() throws {
        let ogg = try XCTUnwrap(URL(string: "https://oldschool.runescape.wiki/w/File:Sea_Shanty_2.ogg"))
        let appAssetOgg = try XCTUnwrap(URL(string: "app-assets://localhost/w/File:Sea_Shanty_2.ogg"))
        XCTAssertFalse(osrsArticleMediaURLResolver.isMediaFileURL(ogg))
        XCTAssertEqual(ArticleViewModel.articleNavigationDecision(for: ogg), .allow)
        XCTAssertEqual(ArticleViewModel.articleNavigationDecision(for: appAssetOgg), .external(ogg))
    }

    @MainActor
    func testArticleLinksStillRouteToAppArticle() throws {
        let article = try XCTUnwrap(URL(string: "https://oldschool.runescape.wiki/w/Abyssal_whip"))
        XCTAssertEqual(
            ArticleViewModel.articleNavigationDecision(for: article),
            .appArticle(article)
        )
    }

    func testSessionParsesGalleryPayload() throws {
        let payload: [String: Any] = [
            "index": 1,
            "items": [
                [
                    "thumbnailUrl": "https://oldschool.runescape.wiki/images/thumb/a/ab/One.png/120px-One.png",
                    "originalUrl": "https://oldschool.runescape.wiki/images/a/ab/One.png",
                    "fileTitle": "File:One.png",
                    "caption": "First"
                ],
                [
                    "thumbnailUrl": "https://oldschool.runescape.wiki/images/thumb/c/cd/Two.png/120px-Two.png",
                    "originalUrl": "https://oldschool.runescape.wiki/images/c/cd/Two.png",
                    "fileTitle": "File:Two.png",
                    "caption": "Second"
                ]
            ]
        ]
        let session = try XCTUnwrap(osrsArticleMediaViewerSession.parse(payload))
        XCTAssertEqual(session.items.count, 2)
        XCTAssertEqual(session.initialIndex, 1)
        XCTAssertEqual(session.items[1].caption, "Second")
    }

    func testSessionParsesNumericIndexFromNSNumber() throws {
        let payload: [String: Any] = [
            "index": NSNumber(value: 1),
            "items": [
                [
                    "thumbnailUrl": "https://oldschool.runescape.wiki/images/a/ab/One.png",
                    "originalUrl": "https://oldschool.runescape.wiki/images/a/ab/One.png",
                    "fileTitle": "File:One.png",
                    "caption": "First"
                ],
                [
                    "thumbnailUrl": "https://oldschool.runescape.wiki/images/c/cd/Two.png",
                    "originalUrl": "https://oldschool.runescape.wiki/images/c/cd/Two.png",
                    "fileTitle": "File:Two.png",
                    "caption": "Second"
                ]
            ]
        ]
        let session = try XCTUnwrap(osrsArticleMediaViewerSession.parse(payload))
        XCTAssertEqual(session.initialIndex, 1)
    }

    func testImageLoaderDecodesStaticPng() throws {
        let png = try XCTUnwrap(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X59QAAAAASUVORK5CYII="))
        XCTAssertNotNil(osrsArticleMediaImageLoader.image(from: png))
    }

    func testFittedRectStaysInsideViewportWithMargins() {
        let bounds = CGRect(x: 0, y: 0, width: 390, height: 844)
        let safe = UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0)
        let fitted = osrsArticleMediaLayout.fittedRect(
            imageSize: CGSize(width: 1287, height: 1485),
            in: bounds,
            safeArea: safe
        )
        let available = osrsArticleMediaLayout.availableViewport(in: bounds, safeArea: safe)
        XCTAssertTrue(available.contains(fitted.insetBy(dx: 0.5, dy: 0.5)))
        XCTAssertGreaterThan(fitted.minX - bounds.minX, 16)
        XCTAssertGreaterThan(bounds.maxX - fitted.maxX, 16)
        XCTAssertGreaterThan(fitted.minY, safe.top + 8)
        XCTAssertLessThan(fitted.maxY, bounds.maxY - safe.bottom)
        let insets = osrsArticleMediaLayout.restingContentInsets(fitted: fitted, in: bounds)
        XCTAssertGreaterThanOrEqual(insets.left, 20)
        XCTAssertGreaterThanOrEqual(insets.right, 20)
        XCTAssertEqual(insets.left + fitted.width + insets.right, bounds.width, accuracy: 0.5)
        XCTAssertEqual(insets.top + fitted.height + insets.bottom, bounds.height, accuracy: 0.5)
    }

    func testOpenTransitionNeverHeroesFromUnknownOrLargerSource() {
        XCTAssertNil(
            osrsArticleMediaOpenTransition.hero(
                from: CGRect(x: 10, y: 10, width: 80, height: 90),
                to: .zero
            )
        )
        XCTAssertNil(
            osrsArticleMediaOpenTransition.hero(
                from: CGRect(x: 0, y: 0, width: 390, height: 844),
                to: CGRect(x: 20, y: 80, width: 220, height: 250)
            ),
            "full-screen source would zoom out; fade instead"
        )
        let hero = osrsArticleMediaOpenTransition.hero(
            from: CGRect(x: 40, y: 120, width: 26, height: 29),
            to: CGRect(x: 40, y: 180, width: 260, height: 290)
        )
        XCTAssertNotNil(hero)
        XCTAssertLessThanOrEqual(hero?.scale ?? 2, 1)
        XCTAssertGreaterThan(hero?.scale ?? 0, 0.02)
    }

    func testPrepareForDisplayKeepsStaticImage() throws {
        let png = try XCTUnwrap(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X59QAAAAASUVORK5CYII="))
        let image = try XCTUnwrap(osrsArticleMediaImageLoader.image(from: png))
        let prepared = try XCTUnwrap(osrsArticleMediaImageLoader.prepareForDisplay(image))
        XCTAssertEqual(prepared.cgImage?.width, image.cgImage?.width)
        XCTAssertEqual(prepared.cgImage?.height, image.cgImage?.height)
        XCTAssertEqual(prepared.scale, image.scale)
    }

    func testSamplingUsesNearestMagnificationForEveryImageSize() {
        let small = CALayer()
        let large = CALayer()
        osrsArticleMediaSampling.apply(to: small)
        osrsArticleMediaSampling.apply(to: large)
        XCTAssertEqual(small.magnificationFilter, .nearest)
        XCTAssertEqual(large.magnificationFilter, .nearest)
        XCTAssertEqual(small.minificationFilter, .linear)
        XCTAssertEqual(large.minificationFilter, .linear)
        XCTAssertTrue(
            osrsArticleMediaSampling.isUpscaling(
                source: CGSize(width: 26, height: 29),
                destination: CGSize(width: 260, height: 290)
            )
        )
        XCTAssertTrue(
            osrsArticleMediaLayout.usesNearestNeighborUpscaling(
                imageSize: CGSize(width: 200, height: 240),
                destination: CGSize(width: 400, height: 480)
            )
        )
        XCTAssertFalse(
            osrsArticleMediaLayout.usesNearestNeighborUpscaling(
                imageSize: CGSize(width: 1287, height: 1485),
                destination: CGSize(width: 350, height: 404)
            )
        )
        XCTAssertGreaterThan(osrsArticleMediaLayout.pixelArtMaxSide, 0)
    }

    func testNearestNeighborKeepsAdjacentPixelsIdenticalInsideATexel() {
        let source = osrsArticleMediaPixelArt.checkerboard(size: 2)
        let nearest = osrsArticleMediaPixelArt.render(source, to: CGSize(width: 40, height: 40), nearestNeighbor: true)
        let samples = osrsArticleMediaPixelArt.adjacentPixelsInsideTexel(
            in: nearest,
            sourceWidth: 2,
            sourceHeight: 2,
            texelX: 0,
            texelY: 0
        )
        XCTAssertEqual(samples.0, samples.1)
        XCTAssertNotEqual(samples.0, 0)
    }

    func testNearestNeighborIdentityForImageAtLeast128pxAtFittedScaleAnd2xZoom() {
        let source = osrsArticleMediaPixelArt.checkerboard(size: 200)
        XCTAssertGreaterThanOrEqual(max(source.size.width, source.size.height), osrsArticleMediaLayout.pixelArtMaxSide)
        let fitted = osrsArticleMediaPixelArt.render(source, to: CGSize(width: 600, height: 600), nearestNeighbor: true)
        let fittedSamples = osrsArticleMediaPixelArt.adjacentPixelsInsideTexel(
            in: fitted,
            sourceWidth: 200,
            sourceHeight: 200,
            texelX: 40,
            texelY: 40
        )
        XCTAssertEqual(fittedSamples.0, fittedSamples.1)
        XCTAssertNotEqual(fittedSamples.0, 0)
        let zoomed = osrsArticleMediaPixelArt.render(source, to: CGSize(width: 1200, height: 1200), nearestNeighbor: true)
        let zoomedSamples = osrsArticleMediaPixelArt.adjacentPixelsInsideTexel(
            in: zoomed,
            sourceWidth: 200,
            sourceHeight: 200,
            texelX: 40,
            texelY: 40
        )
        XCTAssertEqual(zoomedSamples.0, zoomedSamples.1)
        let view = UIImageView(image: source)
        osrsArticleMediaSampling.apply(to: view.layer)
        view.bounds = CGRect(x: 0, y: 0, width: 600, height: 600)
        view.contentMode = .scaleToFill
        view.layer.contentsScale = 1
        let layerSnapshot = osrsArticleMediaPixelArt.snapshot(view, scale: 1)
        XCTAssertEqual(view.layer.magnificationFilter, .nearest)
        XCTAssertEqual(view.layer.minificationFilter, .linear)
        XCTAssertGreaterThan(layerSnapshot.size.width, 1)
    }

    @MainActor
    func testCollectorKeepsInfoboxAndDropsTableIcons() throws {
        let root = try repositoryRoot()
        let script = try String(
            contentsOf: root.appendingPathComponent("shared/js/osrs_article_media_viewer.js"),
            encoding: .utf8
        )
        let html = """
        <!doctype html><html><body>
        <div id="mw-content-text" class="mw-parser-output">
          <table class="infobox"><tr><td class="infobox-image inventory-image">
            <a href="/w/File:Abyssal_whip.png"><img src="https://oldschool.runescape.wiki/images/Abyssal_whip.png" width="26" height="29" data-file-width="26" data-file-height="29" alt="Abyssal whip"></a>
          </td></tr></table>
          <figure class="mw-halign-left"><a href="/w/File:Abyssal_whip_detail.png"><img src="https://oldschool.runescape.wiki/images/thumb/Abyssal_whip_detail.png/130px-Abyssal_whip_detail.png" width="130" height="150" data-file-width="1287"></a></figure>
          <figure><img src="https://oldschool.runescape.wiki/images/Energy_Drain.gif" width="150" height="150" data-file-width="150"></figure>
          <figure><img src="https://oldschool.runescape.wiki/images/Member_icon.png" width="20" height="20" data-file-width="20"></figure>
          <table class="wikitable"><tr><td>
            <a href="/w/File:Bronze_sword.png"><img src="https://oldschool.runescape.wiki/images/Bronze_sword.png" width="24" height="24" data-file-width="24" alt="Equipment Stats"></a>
          </td></tr></table>
          <table class="navbox"><tr><td><img src="https://oldschool.runescape.wiki/images/Nav.png" width="48" height="48" data-file-width="48"></td></tr></table>
          <table class="infobox-bonuses"><tr><td class="infobox-bonuses-image"><a href="/w/File:Abyssal_whip_equipped_male.png"><img src="https://oldschool.runescape.wiki/images/Abyssal_whip_equipped_male.png" width="149" height="300" data-file-width="701"></a></td></tr></table>
          <p><img src="https://oldschool.runescape.wiki/images/tiny.png" width="20" height="20" data-file-width="20"></p>
          <figure><img src="data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==" data-osrs-deferred-src="https://oldschool.runescape.wiki/images/Abyssal_whip_detail_historical.png" width="120" height="120" data-file-width="400"></figure>
        </div>
        <script>\(script)</script>
        </body></html>
        """
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let loaded = expectation(description: "html")
        let delegate = osrsMediaViewerWKLoader(loaded)
        webView.navigationDelegate = delegate
        webView.loadHTMLString(html, baseURL: URL(string: "https://oldschool.runescape.wiki/"))
        wait(for: [loaded], timeout: 8)

        let collected = expectation(description: "collect")
        var titles: [String] = []
        webView.evaluateJavaScript(
            "JSON.stringify((window.osrsCollectArticleMedia() || []).map(function(item){ return item.fileTitle || item.originalUrl; }))"
        ) { result, error in
            XCTAssertNil(error)
            if let json = result as? String,
               let data = json.data(using: .utf8),
               let parsed = try? JSONSerialization.jsonObject(with: data) as? [String] {
                titles = parsed
            }
            collected.fulfill()
        }
        wait(for: [collected], timeout: 4)
        let joined = titles.joined(separator: " | ").lowercased()
        XCTAssertTrue(titles.count >= 2 && titles.count <= 12, "expected a small content gallery, got \(titles)")
        XCTAssertTrue(joined.contains("abyssal whip"), "infobox sprite should stay: \(titles)")
        XCTAssertTrue(joined.contains("detail"), "detail figure should stay: \(titles)")
        XCTAssertTrue(joined.contains("historical"), "deferred placeholder figure should stay: \(titles)")
        XCTAssertFalse(joined.contains("bronze"), "table sprite should drop: \(titles)")
        XCTAssertFalse(joined.contains("equipped"), "bonuses image should drop: \(titles)")
        XCTAssertFalse(joined.contains("member"), "icon figure should drop: \(titles)")
        XCTAssertFalse(joined.contains("nav.png"), "navbox should drop: \(titles)")
    }

    func testSharedMediaViewerScriptMatchesPlatformCopy() throws {
        let root = try repositoryRoot()
        let shared = try String(
            contentsOf: root.appendingPathComponent("shared/js/osrs_article_media_viewer.js"),
            encoding: .utf8
        )
        let ios = try String(
            contentsOf: root.appendingPathComponent("platforms/ios/osrswiki/Assets/web/osrs_article_media_viewer.js"),
            encoding: .utf8
        )
        XCTAssertEqual(shared, ios)
        XCTAssertTrue(shared.contains("window.osrsCollectArticleMedia"))
        XCTAssertTrue(shared.contains("articleLinkWrapsImage"))
        XCTAssertFalse(shared.contains("mw.util"))
    }

    private func repositoryRoot() throws -> URL {
        var url = URL(fileURLWithPath: #filePath)
        while url.pathComponents.count > 1 {
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("AGENTS.md").path),
               FileManager.default.fileExists(atPath: url.appendingPathComponent("platforms/ios/osrswiki.xcodeproj").path) {
                return url
            }
            url.deleteLastPathComponent()
        }
        throw XCTSkip("Could not locate repository root from \(#filePath)")
    }
}
