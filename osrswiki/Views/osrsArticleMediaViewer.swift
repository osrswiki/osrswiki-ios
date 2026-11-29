import ImageIO
import SwiftUI
import UIKit

final class osrsArticleMediaViewerController: UIViewController, UIPageViewControllerDataSource, UIPageViewControllerDelegate, UIGestureRecognizerDelegate {
    private let session: osrsArticleMediaViewerSession
    private let onDismiss: () -> Void

    private let dimmingView = UIView()
    private let heroImageView = UIImageView()
    private let closeButton = UIButton(type: .system)
    private let positionLabel = UILabel()
    private let captionLabel = UILabel()
    private let hitchLabel = UILabel()
    private let chromeStack = UIStackView()
    private let pager: UIPageViewController
    private var pages: [Int: osrsArticleMediaPageController] = [:]
    private var currentIndex: Int
    private var isDismissing = false
    private var hasRevealed = false
    private var sourceRectInView: CGRect?

    init(session: osrsArticleMediaViewerSession, sourceRectInView: CGRect? = nil, onDismiss: @escaping () -> Void) {
        self.session = session
        self.currentIndex = session.initialIndex
        self.sourceRectInView = sourceRectInView
        self.onDismiss = onDismiss
        self.pager = UIPageViewController(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            options: [.interPageSpacing: 20]
        )
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
        modalPresentationCapturesStatusBarAppearance = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.accessibilityIdentifier = "osrs_media_viewer"
        view.accessibilityViewIsModal = true

        dimmingView.backgroundColor = .black
        dimmingView.alpha = 0
        dimmingView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(dimmingView)

        pager.dataSource = session.items.count > 1 ? self : nil
        pager.delegate = self
        addChild(pager)
        pager.view.translatesAutoresizingMaskIntoConstraints = false
        pager.view.backgroundColor = .clear
        pager.view.alpha = 0
        view.addSubview(pager.view)
        pager.didMove(toParent: self)

        heroImageView.contentMode = .scaleAspectFit
        heroImageView.clipsToBounds = true
        heroImageView.isHidden = true
        osrsArticleMediaSampling.apply(to: heroImageView.layer)
        view.addSubview(heroImageView)

        hitchLabel.isAccessibilityElement = true
        hitchLabel.accessibilityIdentifier = "osrs_media_viewer_hitch_count"
        hitchLabel.accessibilityValue = osrsArticleMediaFrameProbe.shared.summary
        hitchLabel.text = ""
        hitchLabel.font = .monospacedSystemFont(ofSize: 1, weight: .regular)
        hitchLabel.textColor = .clear
        hitchLabel.translatesAutoresizingMaskIntoConstraints = false

        closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        closeButton.tintColor = .white
        closeButton.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        closeButton.layer.cornerRadius = 18
        closeButton.accessibilityIdentifier = "osrs_media_viewer_close"
        closeButton.accessibilityLabel = "Close"
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.alpha = 0

        positionLabel.textColor = .white
        positionLabel.font = .preferredFont(forTextStyle: .subheadline)
        positionLabel.textAlignment = .center
        positionLabel.accessibilityIdentifier = "osrs_media_viewer_position"

        captionLabel.textColor = .white
        captionLabel.font = .preferredFont(forTextStyle: .footnote)
        captionLabel.textAlignment = .center
        captionLabel.numberOfLines = 3
        captionLabel.accessibilityIdentifier = "osrs_media_viewer_caption"

        chromeStack.axis = .vertical
        chromeStack.alignment = .center
        chromeStack.spacing = 6
        chromeStack.addArrangedSubview(positionLabel)
        chromeStack.addArrangedSubview(captionLabel)
        chromeStack.translatesAutoresizingMaskIntoConstraints = false
        chromeStack.alpha = 0
        view.addSubview(chromeStack)
        view.addSubview(closeButton)
        view.addSubview(hitchLabel)

        NSLayoutConstraint.activate([
            dimmingView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimmingView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimmingView.topAnchor.constraint(equalTo: view.topAnchor),
            dimmingView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            pager.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pager.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pager.view.topAnchor.constraint(equalTo: view.topAnchor),
            pager.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            closeButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            chromeStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            chromeStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            chromeStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            hitchLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hitchLabel.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            hitchLabel.widthAnchor.constraint(equalToConstant: 1),
            hitchLabel.heightAnchor.constraint(equalToConstant: 1)
        ])

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleDismissPan(_:)))
        pan.delegate = self
        view.addGestureRecognizer(pan)

        if let start = page(at: currentIndex) {
            pager.setViewControllers([start], direction: .forward, animated: false)
        }
        updateChrome()
        updatePageAccessibility()
        prefetchNeighbors(around: currentIndex)
        osrsArticleMediaFrameProbe.shared.start()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        osrsArticleMediaFrameProbe.shared.stop()
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerBefore viewController: UIViewController
    ) -> UIViewController? {
        guard let page = viewController as? osrsArticleMediaPageController else {
            return nil
        }
        return self.page(at: page.index - 1)
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerAfter viewController: UIViewController
    ) -> UIViewController? {
        guard let page = viewController as? osrsArticleMediaPageController else {
            return nil
        }
        return self.page(at: page.index + 1)
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        guard completed, let page = pageViewController.viewControllers?.first as? osrsArticleMediaPageController else {
            hitchLabel.accessibilityValue = osrsArticleMediaFrameProbe.shared.summary
            return
        }
        currentIndex = page.index
        updateChrome()
        updatePageAccessibility()
        prefetchNeighbors(around: currentIndex)
        hitchLabel.accessibilityValue = osrsArticleMediaFrameProbe.shared.summary
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else {
            return true
        }
        let velocity = pan.velocity(in: view)
        return currentPage()?.isAtRestingZoom == true && abs(velocity.y) > abs(velocity.x)
    }

    @objc private func closeTapped() {
        dismissViewer()
    }

    @objc private func handleDismissPan(_ gesture: UIPanGestureRecognizer) {
        guard currentPage()?.isAtRestingZoom == true, !isDismissing else {
            return
        }
        let translation = gesture.translation(in: view)
        switch gesture.state {
        case .changed:
            let progress = min(max(translation.y / view.bounds.height, 0), 1)
            pager.view.transform = CGAffineTransform(translationX: 0, y: max(translation.y, 0))
            dimmingView.alpha = 1 - progress
            chromeStack.alpha = 1 - progress
            closeButton.alpha = 1 - progress
        case .ended, .cancelled:
            let velocity = gesture.velocity(in: view)
            if translation.y > 120 || velocity.y > 900 {
                dismissViewer(fromOffset: translation.y)
                return
            }
            UIView.animate(withDuration: 0.22) {
                self.pager.view.transform = .identity
                self.dimmingView.alpha = 1
                self.chromeStack.alpha = 1
                self.closeButton.alpha = 1
            }
        default:
            break
        }
    }

    private func page(at index: Int) -> osrsArticleMediaPageController? {
        guard session.items.indices.contains(index) else {
            return nil
        }
        if let existing = pages[index] {
            return existing
        }
        let controller = osrsArticleMediaPageController(item: session.items[index], index: index)
        controller.onFitted = { [weak self] page in
            self?.revealIfNeeded(from: page)
        }
        pages[index] = controller
        return controller
    }

    private func currentPage() -> osrsArticleMediaPageController? {
        pager.viewControllers?.first as? osrsArticleMediaPageController
    }

    private func updatePageAccessibility() {
        pages.forEach { index, page in
            page.setActiveForAccessibility(index == currentIndex)
        }
    }

    private func updateChrome() {
        let item = session.items[currentIndex]
        positionLabel.text = "\(currentIndex + 1) / \(session.items.count)"
        captionLabel.text = item.caption
        captionLabel.isHidden = item.caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func prefetchNeighbors(around index: Int) {
        for neighbor in [index - 1, index + 1] where session.items.indices.contains(neighbor) {
            osrsArticleMediaImageLoader.prefetch(item: session.items[neighbor])
            _ = page(at: neighbor)
        }
    }

    private func revealIfNeeded(from page: osrsArticleMediaPageController) {
        guard !hasRevealed, page.index == currentIndex, let image = page.fittedImage else {
            return
        }
        hasRevealed = true
        view.layoutIfNeeded()
        let destination = page.fittedRectInView(view)
        if let source = sourceRectInView,
           osrsArticleMediaOpenTransition.hero(from: source, to: destination) != nil {
            playHero(image: image, from: source, to: destination)
        } else {
            dimmingView.alpha = 1
            pager.view.alpha = 1
            chromeStack.alpha = 1
            closeButton.alpha = 1
        }
    }

    private func playHero(image: UIImage, from source: CGRect, to destination: CGRect) {
        heroImageView.image = image
        heroImageView.frame = source
        heroImageView.isHidden = false
        osrsArticleMediaSampling.apply(to: heroImageView.layer)
        chromeStack.alpha = 0
        closeButton.alpha = 0
        UIView.animate(withDuration: 0.28, delay: 0, options: [.curveEaseOut]) {
            self.heroImageView.frame = destination
            self.dimmingView.alpha = 1
            self.chromeStack.alpha = 1
            self.closeButton.alpha = 1
        } completion: { _ in
            self.pager.view.alpha = 1
            self.heroImageView.isHidden = true
        }
    }

    private func dismissViewer(fromOffset offset: CGFloat = 0) {
        guard !isDismissing else {
            return
        }
        isDismissing = true
        osrsArticleMediaFrameProbe.shared.stop()
        UIView.animate(withDuration: 0.22, animations: {
            self.dimmingView.alpha = 0
            self.chromeStack.alpha = 0
            self.closeButton.alpha = 0
            self.pager.view.alpha = 0
            self.pager.view.transform = CGAffineTransform(translationX: 0, y: max(offset, 0) + 80)
        }, completion: { _ in
            self.dismiss(animated: false) {
                self.onDismiss()
            }
        })
    }
}

private final class osrsArticleMediaZoomScrollView: UIScrollView {
    var shouldBeginPan: ((UIPanGestureRecognizer) -> Bool)?

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if let pan = gestureRecognizer as? UIPanGestureRecognizer,
           pan == panGestureRecognizer,
           let shouldBeginPan {
            return shouldBeginPan(pan)
        }
        return super.gestureRecognizerShouldBegin(gestureRecognizer)
    }
}

final class osrsArticleMediaPageController: UIViewController, UIScrollViewDelegate {
    let item: osrsArticleMediaItem
    let index: Int
    var onFitted: ((osrsArticleMediaPageController) -> Void)?
    private(set) var fittedImage: UIImage?
    private(set) var restingFittedRect: CGRect = .zero

    private let scrollView = osrsArticleMediaZoomScrollView()
    private let imageView = UIImageView()
    private let spinner = UIActivityIndicatorView(style: .large)
    private var loadGeneration = 0
    private var needsFit = true
    private var hasAnnouncedFit = false

    init(item: osrsArticleMediaItem, index: Int) {
        self.item = item
        self.index = index
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var isAtRestingZoom: Bool {
        scrollView.zoomScale <= scrollView.minimumZoomScale + 0.02
    }

    func setActiveForAccessibility(_ active: Bool) {
        imageView.accessibilityIdentifier = active ? "osrs_media_viewer_image" : "osrs_media_viewer_image_prefetch"
    }

    func fittedRectInView(_ target: UIView) -> CGRect {
        if restingFittedRect.width > 1 {
            return view.convert(restingFittedRect, to: target)
        }
        return imageView.convert(imageView.bounds, to: target)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        scrollView.delegate = self
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 5
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.bouncesZoom = true
        scrollView.alwaysBounceHorizontal = false
        scrollView.alwaysBounceVertical = false
        scrollView.backgroundColor = .black
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        osrsArticleMediaSampling.apply(to: scrollView.layer)
        view.addSubview(scrollView)

        imageView.contentMode = .scaleToFill
        imageView.clipsToBounds = true
        osrsArticleMediaSampling.apply(to: imageView.layer)
        imageView.isUserInteractionEnabled = true
        imageView.isAccessibilityElement = true
        imageView.accessibilityIdentifier = "osrs_media_viewer_image"
        imageView.alpha = 0
        scrollView.addSubview(imageView)

        spinner.color = .white
        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.accessibilityIdentifier = "osrs_media_viewer_loading"
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)
        scrollView.shouldBeginPan = { [weak self] _ in
            self?.shouldBeginZoomPan() ?? true
        }

        spinner.startAnimating()
        loadItem()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        applyFit(resetZoom: needsFit)
        if needsFit, imageView.image != nil, restingFittedRect.width > 1 {
            needsFit = false
            announceFitIfNeeded()
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        osrsArticleMediaSampling.apply(to: imageView.layer)
        osrsArticleMediaSampling.apply(to: scrollView.layer)
        centerImage()
    }

    private func shouldBeginZoomPan() -> Bool {
        if isAtRestingZoom {
            return false
        }
        let velocity = scrollView.panGestureRecognizer.velocity(in: view)
        guard abs(velocity.x) > abs(velocity.y) else {
            return true
        }
        let inset = scrollView.adjustedContentInset
        let minX = -inset.left
        let maxX = scrollView.contentSize.width - scrollView.bounds.width + inset.right
        if velocity.x < 0, scrollView.contentOffset.x >= maxX - 1 {
            return false
        }
        if velocity.x > 0, scrollView.contentOffset.x <= minX + 1 {
            return false
        }
        return true
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if !isAtRestingZoom {
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
            return
        }
        let point = gesture.location(in: imageView)
        let zoomRect = CGRect(x: point.x - 40, y: point.y - 40, width: 80, height: 80)
        scrollView.zoom(to: zoomRect, animated: true)
    }

    private func loadItem() {
        loadGeneration += 1
        let generation = loadGeneration
        osrsArticleMediaImageLoader.load(item: item) { [weak self] image, isOriginal in
            guard let self, generation == self.loadGeneration else {
                return
            }
            self.imageView.image = image
            self.applyPixelArtFilter()
            self.needsFit = true
            self.applyFit(resetZoom: true)
            if isOriginal || item.originalURL == item.thumbnailURL {
                self.spinner.stopAnimating()
            }
            if self.restingFittedRect.width > 1 {
                self.needsFit = false
                self.announceFitIfNeeded()
            }
        }
    }

    private func applyPixelArtFilter() {
        osrsArticleMediaSampling.apply(to: imageView.layer)
    }

    private func applyFit(resetZoom: Bool) {
        guard let image = imageView.image, scrollView.bounds.width > 1, scrollView.bounds.height > 1 else {
            imageView.alpha = 0
            return
        }
        let fitted = osrsArticleMediaLayout.fittedRect(
            imageSize: image.size,
            in: view.bounds,
            safeArea: view.safeAreaInsets
        )
        guard fitted.width > 1, fitted.height > 1 else {
            imageView.alpha = 0
            return
        }
        restingFittedRect = fitted
        fittedImage = image
        imageView.frame = CGRect(origin: .zero, size: fitted.size)
        scrollView.contentSize = fitted.size
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 5
        if resetZoom {
            scrollView.zoomScale = 1
            scrollView.setContentOffset(.zero, animated: false)
        } else {
            scrollView.zoomScale = min(
                max(scrollView.zoomScale, scrollView.minimumZoomScale),
                scrollView.maximumZoomScale
            )
        }
        centerImage()
        imageView.alpha = 1
    }

    private func announceFitIfNeeded() {
        guard !hasAnnouncedFit, imageView.alpha > 0.9, restingFittedRect.width > 1 else {
            return
        }
        hasAnnouncedFit = true
        onFitted?(self)
    }

    private func centerImage() {
        if isAtRestingZoom, restingFittedRect.width > 1, restingFittedRect.height > 1 {
            scrollView.contentInset = osrsArticleMediaLayout.restingContentInsets(
                fitted: restingFittedRect,
                in: view.bounds
            )
            return
        }
        let contentWidth = imageView.frame.width
        let contentHeight = imageView.frame.height
        let horizontal = max((scrollView.bounds.width - contentWidth) / 2, 0)
        let vertical = max((scrollView.bounds.height - contentHeight) / 2, 0)
        scrollView.contentInset = UIEdgeInsets(
            top: vertical,
            left: horizontal,
            bottom: vertical,
            right: horizontal
        )
    }
}

enum osrsArticleMediaImageLoader {
    private static let cache = NSCache<NSURL, UIImage>()

    static func prefetch(item: osrsArticleMediaItem) {
        load(item: item) { _, _ in }
    }

    static func load(item: osrsArticleMediaItem, completion: @escaping (UIImage?, Bool) -> Void) {
        load(url: item.thumbnailURL) { thumbnail in
            if let thumbnail {
                DispatchQueue.main.async {
                    completion(thumbnail, item.originalURL == item.thumbnailURL)
                }
            }
            if item.originalURL == item.thumbnailURL {
                if thumbnail == nil {
                    DispatchQueue.main.async {
                        completion(nil, true)
                    }
                }
                return
            }
            load(url: item.originalURL) { original in
                DispatchQueue.main.async {
                    completion(original ?? thumbnail, true)
                }
            }
        }
    }

    private static func load(url: URL, completion: @escaping (UIImage?) -> Void) {
        if let cached = cache.object(forKey: url as NSURL) {
            completion(cached)
            return
        }
        var request = URLRequest(url: url)
        request.setValue(
            osrsWikiApiStewardship.appUserAgent("media-viewer"),
            forHTTPHeaderField: "User-Agent"
        )
        URLSession.shared.dataTask(with: request) { data, _, _ in
            guard let data else {
                completion(nil)
                return
            }
            guard let decoded = image(from: data) else {
                completion(nil)
                return
            }
            let prepared = prepareForDisplay(decoded)
            cache.setObject(prepared, forKey: url as NSURL)
            completion(prepared)
        }.resume()
    }

    static func prepareForDisplay(_ image: UIImage) -> UIImage {
        // Keep the decoded native buffer. `preparingForDisplay()` can resample
        // onto the screen scale with bilinear filtering, which would hide
        // nearest-neighbor magnification on the image view.
        image
    }

    static func image(from data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return UIImage(data: data)
        }
        let count = CGImageSourceGetCount(source)
        if count <= 1 {
            return UIImage(data: data)
        }
        var frames: [UIImage] = []
        var duration: Double = 0
        for index in 0..<count {
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, index, nil) else {
                continue
            }
            frames.append(UIImage(cgImage: cgImage))
            duration += frameDuration(source: source, index: index)
        }
        guard !frames.isEmpty else {
            return UIImage(data: data)
        }
        return UIImage.animatedImage(with: frames, duration: max(duration, 0.08))
    }

    private static func frameDuration(source: CGImageSource, index: Int) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let unclamped = gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double
        let delay = unclamped ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double) ?? 0.1
        return delay < 0.02 ? 0.1 : delay
    }
}

struct osrsArticleMediaViewerPresenter: UIViewControllerRepresentable {
    @Binding var session: osrsArticleMediaViewerSession?
    var sourceWebView: UIView?

    func makeCoordinator() -> Coordinator {
        Coordinator(session: $session)
    }

    func makeUIViewController(context: Context) -> UIViewController {
        let host = UIViewController()
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        return host
    }

    func updateUIViewController(_ host: UIViewController, context: Context) {
        context.coordinator.sync(session: session, host: host, sourceWebView: sourceWebView)
    }

    final class Coordinator {
        private var binding: Binding<osrsArticleMediaViewerSession?>
        private weak var presented: osrsArticleMediaViewerController?

        init(session: Binding<osrsArticleMediaViewerSession?>) {
            self.binding = session
        }

        func sync(session: osrsArticleMediaViewerSession?, host: UIViewController, sourceWebView: UIView?) {
            if let session {
                if presented == nil {
                    guard host.view.window != nil else {
                        DispatchQueue.main.async { [weak self] in
                            self?.sync(session: session, host: host, sourceWebView: sourceWebView)
                        }
                        return
                    }
                    let sourceRect = session.sourceRect.flatMap { rect -> CGRect? in
                        guard let sourceWebView, let window = sourceWebView.window else {
                            return rect
                        }
                        let inWindow = sourceWebView.convert(rect, to: window)
                        return host.view.convert(inWindow, from: window)
                    }
                    let controller = osrsArticleMediaViewerController(
                        session: session,
                        sourceRectInView: sourceRect
                    ) { [weak self] in
                        self?.presented = nil
                        self?.binding.wrappedValue = nil
                    }
                    presented = controller
                    presentationHost(from: host).present(controller, animated: false)
                }
            } else if let presented {
                presented.dismiss(animated: true)
                self.presented = nil
            }
        }

        private func presentationHost(from host: UIViewController) -> UIViewController {
            let root = host.view.window?.rootViewController ?? host
            var presenter = root
            while let shown = presenter.presentedViewController,
                  !(shown is osrsArticleMediaViewerController) {
                presenter = shown
            }
            return presenter
        }
    }
}
