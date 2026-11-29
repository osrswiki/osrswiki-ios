import CoreGraphics
import Foundation

enum osrsArticleMediaURLResolver {
    static let imageExtensions: Set<String> = [
        "gif", "jpg", "jpeg", "png", "webp", "svg", "bmp", "tif", "tiff"
    ]

    static func normalizedWikiURL(from url: URL) -> URL {
        if url.scheme?.lowercased() == "app-assets",
           url.host?.lowercased() == "localhost" {
            var components = URLComponents()
            components.scheme = "https"
            components.host = "oldschool.runescape.wiki"
            components.path = url.path
            components.query = url.query
            components.fragment = url.fragment
            return components.url ?? url
        }
        return url
    }

    static func isMediaFileURL(_ url: URL) -> Bool {
        mediaFileURL(from: url) != nil
    }

    static func mediaFileURL(from url: URL) -> URL? {
        let normalized = normalizedWikiURL(from: url)
        guard osrsWebKitSecurityPolicy.isTrustedWikiHost(normalized.host) else {
            return nil
        }

        let path = normalized.path
        if path.hasPrefix("/images/") {
            return isImageFileName(path) ? normalized : nil
        }

        guard let title = wikiTitle(from: normalized) else {
            return nil
        }
        let namespace = title
            .split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            .first
            .map(String.init)?
            .replacingOccurrences(of: "_", with: " ")
            .lowercased() ?? ""
        let isFileNamespace = namespace == "file" || namespace == "media" || namespace == "image"
        guard isFileNamespace, isImageFileName(title) else {
            return nil
        }
        return normalized
    }

    static func fileTitle(from url: URL) -> String? {
        let normalized = normalizedWikiURL(from: url)
        if let title = wikiTitle(from: normalized), isImageFileName(title) {
            let stripped = title.replacingOccurrences(
                of: "^(File|Media|Image):",
                with: "File:",
                options: [.regularExpression, .caseInsensitive]
            )
            if stripped.lowercased().hasPrefix("file:") {
                return stripped
            }
            return "File:\(title)"
        }
        if normalized.path.hasPrefix("/images/") {
            guard let filename = originalFilename(fromImagePath: normalized.path) else {
                return nil
            }
            return "File:\(filename.replacingOccurrences(of: "_", with: " "))"
        }
        return nil
    }

    static func originalURL(from url: URL) -> URL {
        let normalized = normalizedWikiURL(from: url)
        if let converted = originalURLFromThumbPath(normalized) {
            return converted
        }
        if let title = fileTitle(from: normalized) {
            let filename = String(title.dropFirst("File:".count))
                .replacingOccurrences(of: " ", with: "_")
            if let encoded = filename.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
               let special = URL(string: "https://oldschool.runescape.wiki/wiki/Special:FilePath/\(encoded)") {
                return special
            }
        }
        return normalized
    }

    static func wikiTitle(from url: URL) -> String? {
        let path = url.path
        let raw: String?
        if path.hasPrefix("/w/"), path.count > 3 {
            raw = String(path.dropFirst(3))
        } else if path.hasPrefix("/wiki/"), path.count > 6 {
            raw = String(path.dropFirst(6))
        } else if path == "/index.php" {
            raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first(where: { $0.name == "title" })?
                .value
        } else {
            raw = nil
        }
        guard let raw, !raw.isEmpty else {
            return nil
        }
        return raw.removingPercentEncoding ?? raw
    }

    private static func isImageFileName(_ value: String) -> Bool {
        let name = (value.removingPercentEncoding ?? value)
            .split(separator: "/").last
            .map(String.init) ?? value
        let ext = (name as NSString).pathExtension.lowercased()
        if imageExtensions.contains(ext) {
            return true
        }
        if name.lowercased().contains(".svg.png") {
            return true
        }
        return false
    }

    private static func originalURLFromThumbPath(_ url: URL) -> URL? {
        let parts = url.path.split(separator: "/").map(String.init)
        guard let thumbIndex = parts.firstIndex(of: "thumb"),
              let imagesIndex = parts.firstIndex(of: "images"),
              parts.count > thumbIndex + 3 else {
            if url.path.hasPrefix("/images/") {
                return url
            }
            return nil
        }
        let hash1 = parts[thumbIndex + 1]
        let hash2 = parts[thumbIndex + 2]
        let filename = parts[thumbIndex + 3]
        var rebuilt = Array(parts.prefix(imagesIndex + 1))
        rebuilt.append(contentsOf: [hash1, hash2, filename])
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false) ?? URLComponents()
        components.path = "/" + rebuilt.joined(separator: "/")
        components.query = nil
        components.fragment = nil
        return components.url
    }

    private static func originalFilename(fromImagePath path: String) -> String? {
        let parts = path.split(separator: "/").map(String.init)
        guard let last = parts.last, !last.isEmpty else {
            return nil
        }
        var name = last.replacingOccurrences(of: #"^\d+px-"#, with: "", options: .regularExpression)
        if name.lowercased().hasSuffix(".svg.png") {
            name = String(name.dropLast(4))
        }
        return name.removingPercentEncoding ?? name
    }
}

struct osrsArticleMediaItem: Equatable, Identifiable, Hashable {
    var id: String { fileTitle.isEmpty ? (originalURL.absoluteString + thumbnailURL.absoluteString) : fileTitle }
    var thumbnailURL: URL
    var originalURL: URL
    var fileTitle: String
    var caption: String

    init(thumbnailURL: URL, originalURL: URL, fileTitle: String, caption: String) {
        self.thumbnailURL = thumbnailURL
        self.originalURL = originalURL
        self.fileTitle = fileTitle
        self.caption = caption
    }

    init?(json: [String: Any]) {
        func url(from key: String) -> URL? {
            guard let raw = json[key] as? String, !raw.isEmpty else {
                return nil
            }
            return URL(string: raw).map(osrsArticleMediaURLResolver.normalizedWikiURL(from:))
        }
        guard let thumbnail = url(from: "thumbnailUrl") ?? url(from: "originalUrl") else {
            return nil
        }
        let original = url(from: "originalUrl") ?? osrsArticleMediaURLResolver.originalURL(from: thumbnail)
        self.thumbnailURL = thumbnail
        self.originalURL = original
        self.fileTitle = json["fileTitle"] as? String ?? osrsArticleMediaURLResolver.fileTitle(from: thumbnail) ?? ""
        self.caption = json["caption"] as? String ?? ""
    }
}

struct osrsArticleMediaViewerSession: Identifiable, Equatable {
    let id: UUID
    let items: [osrsArticleMediaItem]
    let initialIndex: Int
    let sourceRect: CGRect?

    init(items: [osrsArticleMediaItem], initialIndex: Int, sourceRect: CGRect? = nil, id: UUID = UUID()) {
        self.id = id
        self.items = items
        self.initialIndex = min(max(initialIndex, 0), max(items.count - 1, 0))
        self.sourceRect = sourceRect
    }

    static func parse(_ payload: Any) -> osrsArticleMediaViewerSession? {
        let json: [String: Any]
        if let dictionary = payload as? [String: Any] {
            json = dictionary
        } else if let string = payload as? String,
                  let data = string.data(using: .utf8),
                  let dictionary = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            json = dictionary
        } else {
            return nil
        }

        let rawItems: [[String: Any]]
        if let typed = json["items"] as? [[String: Any]] {
            rawItems = typed
        } else if let array = json["items"] as? [Any] {
            rawItems = array.compactMap { $0 as? [String: Any] }
        } else {
            rawItems = []
        }
        let items = rawItems.compactMap { osrsArticleMediaItem(json: $0) }
        guard !items.isEmpty else {
            return nil
        }
        let index: Int
        if let number = json["index"] as? NSNumber {
            index = number.intValue
        } else if let int = json["index"] as? Int {
            index = int
        } else {
            index = 0
        }
        var sourceRect: CGRect?
        if let rect = json["sourceRect"] as? [String: Any] {
            let x = cgFloat(rect["x"])
            let y = cgFloat(rect["y"])
            let width = cgFloat(rect["width"])
            let height = cgFloat(rect["height"])
            if width > 0, height > 0 {
                sourceRect = CGRect(x: x, y: y, width: width, height: height)
            }
        }
        return osrsArticleMediaViewerSession(items: items, initialIndex: index, sourceRect: sourceRect)
    }

    static func singleFile(_ url: URL) -> osrsArticleMediaViewerSession? {
        guard let mediaURL = osrsArticleMediaURLResolver.mediaFileURL(from: url) else {
            return nil
        }
        let original = osrsArticleMediaURLResolver.originalURL(from: mediaURL)
        let title = osrsArticleMediaURLResolver.fileTitle(from: mediaURL) ?? ""
        let item = osrsArticleMediaItem(
            thumbnailURL: original,
            originalURL: original,
            fileTitle: title,
            caption: title.replacingOccurrences(of: "File:", with: "")
        )
        return osrsArticleMediaViewerSession(items: [item], initialIndex: 0)
    }

    private static func cgFloat(_ value: Any?) -> CGFloat {
        if let number = value as? NSNumber {
            return CGFloat(truncating: number)
        }
        if let number = value as? Double {
            return CGFloat(number)
        }
        if let number = value as? Int {
            return CGFloat(number)
        }
        return 0
    }
}
