//
//  PagedMediaViewerTests.swift
//  PagedMediaViewerTests
//
//  Created by Gorjan Shukov on 25.9.25.
//

import UIKit
import UIKit.UIGestureRecognizerSubclass
import XCTest
@testable import PagedMediaViewer

// MARK: - Mock Classes for Testing

class MockPagedMediaItem: UIView, PagedMediaItem {
    var paused: Bool = false
    var isAnimated: Bool = false
    var animatedItemSnapshotAtCurrentTime: UIImage?
    var animatedItemControlsView: UIView?

    init(isAnimated: Bool = false, hasControls: Bool = false) {
        super.init(frame: .zero)
        self.isAnimated = isAnimated

        if hasControls {
            let controlsView = UIView()
            controlsView.backgroundColor = .blue
            controlsView.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
            self.animatedItemControlsView = controlsView
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

class MockPagedMediaDataSource: PagedMediaDataSource {
    var numberOfItemsToReturn = 3
    var presentationInsets = UIEdgeInsets.zero

    func numberOfItems(in pagedMediaViewController: PagedMediaViewController) -> Int {
        return numberOfItemsToReturn
    }

    func presentationViewInsets(for pagedMediaViewController: PagedMediaViewController) -> UIEdgeInsets {
        return presentationInsets
    }

    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, pagedMediaViewForItemAt index: Int) -> PagedMediaItem {
        return MockPagedMediaItem(isAnimated: index == 0) // First item is animated
    }

    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, originalViewForItemAt index: Int) -> UIView {
        let view = UIView()
        view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        return view
    }
}

class MockPagedMediaDelegate: PagedMediaDelegate {
    var willTransitionToIndex: Int?
    var didTransitionToIndex: Int?
    var didTransitionFromIndex: Int?
    var willDismissIndex: Int?

    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, willTransitionTo index: Int) {
        willTransitionToIndex = index
    }

    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, didTransitionTo toIndex: Int, fromIndex: Int) {
        didTransitionToIndex = toIndex
        didTransitionFromIndex = fromIndex
    }

    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, willDismissToOriginalViewAt index: Int, fromPagedMediaItem mediaItem: PagedMediaItem) {
        willDismissIndex = index
    }
}

class MockMediaViewControllerDataSource: MediaViewControllerDataSource {
    var visibleAreaEdgeInsets: UIEdgeInsets = .zero
    var isControlsViewHidden: Bool = false
}

class ShapedSourceDataSource: MockPagedMediaDataSource {
    let originalView: UIView

    init(originalView: UIView) {
        self.originalView = originalView
    }

    override func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, originalViewForItemAt index: Int) -> UIView {
        return originalView
    }
}

class SizedMediaItem: UIImageView, PagedMediaItem {
    var paused: Bool = false
    var isAnimated: Bool = false
    var isReadyForDisplay: Bool = true

    init(size: CGSize) {
        super.init(image: UIGraphicsImageRenderer(size: size).image { _ in })
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

class SizedItemDataSource: ShapedSourceDataSource {
    override func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, pagedMediaViewForItemAt index: Int) -> PagedMediaItem {
        return SizedMediaItem(size: CGSize(width: 300, height: 200))
    }
}

/// Hands out one prepared item and counts the transition images it is asked for.
class PreparedItemDataSource: PagedMediaDataSource {
    let originalView: UIView
    let item: PagedMediaItem
    var transitionImage: UIImage?
    private(set) var transitionImageRequests = 0

    init(originalView: UIView, item: PagedMediaItem) {
        self.originalView = originalView
        self.item = item
    }

    func numberOfItems(in pagedMediaViewController: PagedMediaViewController) -> Int {
        return 1
    }

    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, pagedMediaViewForItemAt index: Int) -> PagedMediaItem {
        return item
    }

    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, originalViewForItemAt index: Int) -> UIView {
        return originalView
    }

    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, transitionImageForItemAt index: Int) -> UIImage? {
        transitionImageRequests += 1
        return transitionImage ?? originalView.snapshotImage()
    }
}

/// A pan gesture the tests move by hand.
class ScriptedPanGestureRecognizer: UIPanGestureRecognizer {
    var scriptedState: UIGestureRecognizer.State = .possible
    var scriptedTranslation: CGPoint = .zero
    var scriptedVelocity: CGPoint = .zero
    var scriptedLocation: CGPoint = .zero
    private weak var target: AnyObject?
    private var action: Selector?

    override var state: UIGestureRecognizer.State {
        get { scriptedState }
        set { scriptedState = newValue }
    }

    override func addTarget(_ target: Any, action: Selector) {
        self.target = target as AnyObject
        self.action = action
    }

    override func translation(in view: UIView?) -> CGPoint { scriptedTranslation }
    override func setTranslation(_ translation: CGPoint, in view: UIView?) { scriptedTranslation = translation }
    override func velocity(in view: UIView?) -> CGPoint { scriptedVelocity }
    override func location(in view: UIView?) -> CGPoint { scriptedLocation }

    func send(_ state: UIGestureRecognizer.State) {
        scriptedState = state
        guard let target, let action else { return }

        _ = target.perform(action, with: self)
    }
}

class MockTransitionContext: NSObject, UIViewControllerContextTransitioning {
    var onCompletion: (() -> Void)?
    let containerView: UIView
    let isAnimated = true
    let isInteractive: Bool
    let presentationStyle: UIModalPresentationStyle = .custom
    let targetTransform: CGAffineTransform = .identity
    private(set) var transitionWasCancelled = false
    private(set) var completedTransitions: [Bool] = []
    private let viewControllers: [UITransitionContextViewControllerKey: UIViewController]

    init(containerView: UIView, from: UIViewController, to: UIViewController, isInteractive: Bool) {
        self.containerView = containerView
        self.isInteractive = isInteractive
        self.viewControllers = [.from: from, .to: to]
    }

    func updateInteractiveTransition(_ percentComplete: CGFloat) {}
    func finishInteractiveTransition() {}
    func cancelInteractiveTransition() { transitionWasCancelled = true }
    func pauseInteractiveTransition() {}

    func completeTransition(_ didComplete: Bool) {
        onCompletion?()
        completedTransitions.append(didComplete)
    }

    func viewController(forKey key: UITransitionContextViewControllerKey) -> UIViewController? {
        return viewControllers[key]
    }

    func view(forKey key: UITransitionContextViewKey) -> UIView? {
        return key == .from ? viewControllers[.from]?.view : viewControllers[.to]?.view
    }

    func initialFrame(for vc: UIViewController) -> CGRect { containerView.bounds }
    func finalFrame(for vc: UIViewController) -> CGRect { containerView.bounds }
}

// MARK: - Test Cases

@MainActor
class PagedMediaViewerTests: XCTestCase {
    var pagedMediaViewController: PagedMediaViewController!
    var mockDataSource: MockPagedMediaDataSource!
    var mockDelegate: MockPagedMediaDelegate!
    /// The viewer holds its data source weakly
    private var dataSourcesInUse: [PagedMediaDataSource] = []

    override func setUp() {
        super.setUp()
        mockDataSource = MockPagedMediaDataSource()
        mockDelegate = MockPagedMediaDelegate()

        pagedMediaViewController = PagedMediaViewController(initialIndex: 0)
        pagedMediaViewController.pagedMediaDataSource = mockDataSource
        pagedMediaViewController.pagedMediaDelegate = mockDelegate

        // Load view to trigger viewDidLoad
        _ = pagedMediaViewController.view
    }

    override func tearDown() {
        pagedMediaViewController = nil
        mockDataSource = nil
        mockDelegate = nil
        dataSourcesInUse.removeAll()
        super.tearDown()
    }

    // MARK: - PagedMediaViewController Tests

    func testInitialization() {
        XCTAssertEqual(pagedMediaViewController.initialIndex, 0)
        XCTAssertNotNil(pagedMediaViewController.headerViewContainer)
        XCTAssertNotNil(pagedMediaViewController.footerViewContainer)
        XCTAssertTrue(pagedMediaViewController.modalPresentationCapturesStatusBarAppearance)
    }

    func testCurrentIndex() {
        XCTAssertEqual(pagedMediaViewController.currentIndex, 0)
    }

    // MARK: - MediaViewController Tests

    func testMediaViewControllerInitialization() {
        let mediaItem = MockPagedMediaItem()
        let mediaVC = MediaViewController(index: 0, mediaView: mediaItem)

        XCTAssertEqual(mediaVC.index, 0)
        XCTAssertIdentical(mediaVC.mediaView, mediaItem)
    }

    func testMediaViewControllerLifecycle() {
        let mediaItem = MockPagedMediaItem(isAnimated: true)
        let mediaVC = MediaViewController(index: 0, mediaView: mediaItem)

        // Load view
        _ = mediaVC.view

        // Test view appearance
        mediaVC.viewWillAppear(false)
        mediaVC.viewDidAppear(false)
        XCTAssertFalse(mediaItem.paused)

        mediaVC.viewDidDisappear(false)
        XCTAssertTrue(mediaItem.paused)
    }

    @MainActor
    func testMediaViewControllerZoom() {
        let mediaItem = MockPagedMediaItem()
        let mediaVC = MediaViewController(index: 0, mediaView: mediaItem)
        let mockDataSource = MockMediaViewControllerDataSource()
        mediaVC.dataSource = mockDataSource

        // Load view to setup scroll view
        _ = mediaVC.view

        // Test initial zoom scale
        let scrollView = mediaVC.view.subviews.first { $0 is UIScrollView } as? UIScrollView
        XCTAssertNotNil(scrollView)
        XCTAssertEqual(scrollView?.minimumZoomScale, 1.0) // Will be updated in layout

        // Test double tap gesture
        let doubleTapRecognizer = mediaVC.doubleTapRecognizer
        XCTAssertEqual(doubleTapRecognizer.numberOfTapsRequired, 2)
        XCTAssertEqual(doubleTapRecognizer.numberOfTouchesRequired, 1)
    }

    // MARK: - PagedMediaItem Tests

    func testPagedMediaItemProtocol() {
        let mediaItem = MockPagedMediaItem(isAnimated: true, hasControls: true)

        XCTAssertTrue(mediaItem.isAnimated)
        XCTAssertNotNil(mediaItem.animatedItemControlsView)

        // Test pausing
        mediaItem.paused = true
        XCTAssertTrue(mediaItem.paused)

        mediaItem.paused = false
        XCTAssertFalse(mediaItem.paused)
    }

    func testPagedMediaItemDefaultImplementations() {
        let mediaItem = MockPagedMediaItem()

        // Test default implementations
        XCTAssertNil(mediaItem.animatedItemSnapshotAtCurrentTime)
        XCTAssertNil(mediaItem.animatedItemControlsView)
        XCTAssertTrue(mediaItem.isReadyForDisplay)
    }

    // MARK: - UIView Extension Tests

    func testSnapshotImage() {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        view.backgroundColor = .red

        let snapshot = view.snapshotImage()
        XCTAssertNotNil(snapshot)
        XCTAssertEqual(snapshot?.size, view.bounds.size)
    }

    // MARK: - Data Source Default Implementations

    func testDataSourceDefaultImplementations() {
        let dataSource = MockPagedMediaDataSource()
        let pagedMediaVC = PagedMediaViewController(initialIndex: 0)

        let transitionImage = dataSource.pagedMediaViewController(pagedMediaVC, transitionImageForItemAt: 0)
        XCTAssertNotNil(transitionImage) // Should use snapshot from default implementation

        let insets = dataSource.presentationViewInsets(for: pagedMediaVC)
        XCTAssertEqual(insets, .zero)
    }

    // MARK: - PagedMediaSource

    func testSourceFromViewReadsWindowFrameAndTogglesAlpha() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let view = UIView(frame: CGRect(x: 30, y: 40, width: 100, height: 60))
        window.addSubview(view)

        let source = PagedMediaSource(view: view)

        XCTAssertEqual(source.frameInWindow, CGRect(x: 30, y: 40, width: 100, height: 60))

        source.setHidden(true)
        XCTAssertEqual(view.alpha, 0)

        source.setHidden(false)
        XCTAssertEqual(view.alpha, 1)
    }

    func testSourceFromViewReadsCornersAndAspectFill() {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 60))
        view.layer.cornerRadius = 12
        view.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        view.contentMode = .scaleAspectFill

        let source = PagedMediaSource(view: view)

        XCTAssertEqual(source.cornerRadius, 12)
        XCTAssertEqual(source.maskedCorners, [.layerMinXMinYCorner, .layerMaxXMinYCorner])
        XCTAssertEqual(source.contentMode, .scaleAspectFill)
    }

    func testSourceFromViewTreatsNonFillContentModesAsAspectFit() {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 60))
        view.contentMode = .scaleToFill

        XCTAssertEqual(PagedMediaSource(view: view).contentMode, .scaleAspectFit)
    }

    func testSourceDefaultsKeepTheUnroundedAspectFitTransition() {
        let source = PagedMediaSource(frameInWindow: CGRect(x: 0, y: 0, width: 10, height: 10))

        XCTAssertEqual(source.cornerRadius, 0)
        XCTAssertEqual(source.maskedCorners, .allCorners)
        XCTAssertEqual(source.contentMode, .scaleAspectFit)
    }

    func testDataSourceDefaultSourceBridgesToOriginalView() {
        let dataSource = MockPagedMediaDataSource()
        let pagedMediaVC = PagedMediaViewController(initialIndex: 0)

        let source = dataSource.pagedMediaViewController(pagedMediaVC, originalSourceForItemAt: 0)

        // Mock view is 100x100 and not in a window
        XCTAssertEqual(source.frameInWindow.size, CGSize(width: 100, height: 100))
    }

    // MARK: - PagedMediaSourceRegistry

    func testRegistryHasNoSourceForUnrecordedItem() {
        // Retained by the window, `containerView` is weak
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let container = UIView(frame: window.bounds)
        window.addSubview(container)

        let registry = PagedMediaSourceRegistry()
        registry.containerView = container

        XCTAssertNotNil(registry.containerView)
        XCTAssertNil(registry.source(for: AnyHashable("missing")))
    }

    func testRegistryConvertsRecordedFrameIntoWindowSpace() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let container = UIView(frame: CGRect(x: 0, y: 100, width: 320, height: 380))
        window.addSubview(container)

        let registry = PagedMediaSourceRegistry()
        registry.containerView = container
        registry.record(AnyHashable("item"), frameInContainer: CGRect(x: 10, y: 20, width: 80, height: 90))

        let source = registry.source(for: AnyHashable("item"))

        XCTAssertEqual(source?.frameInWindow, CGRect(x: 10, y: 120, width: 80, height: 90))
    }

    func testRegistrySourceHidesAndRevealsItsItem() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let container = UIView(frame: window.bounds)
        window.addSubview(container)

        let registry = PagedMediaSourceRegistry()
        registry.containerView = container
        registry.record(AnyHashable("item"), frameInContainer: CGRect(x: 0, y: 0, width: 10, height: 10))

        let source = registry.source(for: AnyHashable("item"))
        XCTAssertNil(registry.hiddenID)

        source?.setHidden(true)
        XCTAssertEqual(registry.hiddenID, AnyHashable("item"))

        source?.setHidden(false)
        XCTAssertNil(registry.hiddenID)
    }

    func testRegistryFallbackSourceIsCenteredInContainer() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let container = UIView(frame: window.bounds)
        window.addSubview(container)

        let registry = PagedMediaSourceRegistry()
        registry.containerView = container

        let frame = registry.fallbackSource().frameInWindow

        XCTAssertEqual(frame.midX, container.bounds.midX)
        XCTAssertEqual(frame.midY, container.bounds.midY)
        XCTAssertGreaterThan(frame.width, 0)
    }

    // MARK: - PagedMediaTransitionDriver

    private func makeTransitionWindow() -> (UIWindow, UIViewController) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        let presenter = UIViewController()
        window.rootViewController = presenter
        window.makeKeyAndVisible()

        return (window, presenter)
    }

    func testPresentationStartsWithTheSourceShape() {
        let (window, presenter) = makeTransitionWindow()
        let thumbnail = UIView(frame: CGRect(x: 20, y: 100, width: 120, height: 90))
        thumbnail.layer.cornerRadius = 16
        thumbnail.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        thumbnail.contentMode = .scaleAspectFill
        presenter.view.addSubview(thumbnail)

        let dataSource = ShapedSourceDataSource(originalView: thumbnail)
        let viewer = PagedMediaViewController(initialIndex: 0)
        viewer.pagedMediaDataSource = dataSource
        viewer.loadViewIfNeeded()

        let containerView = UIView(frame: window.bounds)
        window.addSubview(containerView)
        let context = MockTransitionContext(containerView: containerView, from: presenter, to: viewer, isInteractive: true)
        let driver = PagedMediaTransitionDriver(transitionDirection: .presentation,
                                                context: context,
                                                panGestureRecognizer: UIPanGestureRecognizer())

        let mediaView = containerView.subviews.compactMap { $0 as? UIImageView }.first

        XCTAssertEqual(mediaView?.layer.cornerRadius, 16)
        XCTAssertEqual(mediaView?.layer.maskedCorners, [.layerMinXMinYCorner, .layerMaxXMinYCorner])
        XCTAssertEqual(mediaView?.contentMode, .scaleAspectFill)
        XCTAssertNotNil(driver)
    }

    func testCancelledDismissalReattachesTheMediaWithItsOwnShapeAfterItLands() {
        let (window, presenter) = makeTransitionWindow()
        let thumbnail = UIView(frame: CGRect(x: 20, y: 100, width: 120, height: 90))
        thumbnail.layer.cornerRadius = 16
        presenter.view.addSubview(thumbnail)

        let dataSource = ShapedSourceDataSource(originalView: thumbnail)
        let viewer = PagedMediaViewController(initialIndex: 1)
        viewer.pagedMediaDataSource = dataSource
        viewer.loadViewIfNeeded()

        let mediaView = viewer.currentViewController!.mediaView
        mediaView.layer.cornerRadius = 7
        mediaView.layer.maskedCorners = [.layerMinXMaxYCorner]
        mediaView.clipsToBounds = false
        let scrollView = mediaView.superview

        let containerView = UIView(frame: window.bounds)
        window.addSubview(containerView)
        let context = MockTransitionContext(containerView: containerView, from: viewer, to: presenter, isInteractive: true)
        let driver = PagedMediaTransitionDriver(transitionDirection: .dismissal,
                                                context: context,
                                                panGestureRecognizer: UIPanGestureRecognizer())

        XCTAssertTrue(mediaView.superview === containerView)

        driver.endInteraction()

        let landed = expectation(description: "transition completes")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { landed.fulfill() }
        wait(for: [landed], timeout: 2)

        XCTAssertEqual(context.completedTransitions, [false])
        XCTAssertTrue(mediaView.superview === scrollView)
        XCTAssertEqual(mediaView.layer.cornerRadius, 7)
        XCTAssertEqual(mediaView.layer.maskedCorners, [.layerMinXMaxYCorner])
        XCTAssertFalse(mediaView.clipsToBounds)
    }

    // MARK: - Content mode on dismissal

    private func makeDismissal(
        from index: Int,
        to thumbnail: UIView,
        isInteractive: Bool,
        prepare: (MockPagedMediaItem) -> Void = { _ in }
    ) -> (driver: PagedMediaTransitionDriver, context: MockTransitionContext, mediaView: MockPagedMediaItem) {
        let (window, presenter) = makeTransitionWindow()
        presenter.view.addSubview(thumbnail)

        let dataSource = ShapedSourceDataSource(originalView: thumbnail)
        let viewer = PagedMediaViewController(initialIndex: index)
        viewer.pagedMediaDataSource = dataSource
        viewer.loadViewIfNeeded()

        let mediaView = viewer.currentViewController!.mediaView as! MockPagedMediaItem
        prepare(mediaView)

        let containerView = UIView(frame: window.bounds)
        window.addSubview(containerView)
        let context = MockTransitionContext(containerView: containerView, from: viewer, to: presenter, isInteractive: isInteractive)
        let driver = PagedMediaTransitionDriver(transitionDirection: .dismissal,
                                                context: context,
                                                panGestureRecognizer: UIPanGestureRecognizer())

        return (driver, context, mediaView)
    }

    private func makeThumbnail(contentMode: UIView.ContentMode) -> UIView {
        let thumbnail = UIView(frame: CGRect(x: 20, y: 100, width: 120, height: 90))
        thumbnail.contentMode = contentMode

        return thumbnail
    }

    private func waitForTransitionToLand() {
        let landed = expectation(description: "transition completes")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { landed.fulfill() }
        wait(for: [landed], timeout: 2)
    }

    func testDismissalGivesTheMediaTheContentModeOfAnAspectFillSource() {
        let dismissal = makeDismissal(from: 1, to: makeThumbnail(contentMode: .scaleAspectFill), isInteractive: true) {
            $0.contentMode = .scaleAspectFit
        }

        XCTAssertEqual(dismissal.mediaView.contentMode, .scaleAspectFill)

        dismissal.driver.endInteraction()
        waitForTransitionToLand()
    }

    func testDismissalGivesTheMediaTheContentModeOfAnAspectFitSource() {
        let dismissal = makeDismissal(from: 1, to: makeThumbnail(contentMode: .scaleAspectFit), isInteractive: true) {
            $0.contentMode = .scaleAspectFill
        }

        XCTAssertEqual(dismissal.mediaView.contentMode, .scaleAspectFit)

        dismissal.driver.endInteraction()
        waitForTransitionToLand()
    }

    func testCancelledDismissalGivesTheMediaItsOwnContentModeBack() {
        let dismissal = makeDismissal(from: 1, to: makeThumbnail(contentMode: .scaleAspectFill), isInteractive: true) {
            $0.contentMode = .center
        }

        dismissal.driver.endInteraction()
        waitForTransitionToLand()

        XCTAssertEqual(dismissal.context.completedTransitions, [false])
        XCTAssertEqual(dismissal.mediaView.contentMode, .center)
    }

    func testDismissalSnapshotOfAnAnimatedItemTakesTheSourceContentMode() {
        let snapshot = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 20)).image { _ in }
        let dismissal = makeDismissal(from: 0, to: makeThumbnail(contentMode: .scaleAspectFill), isInteractive: false) {
            $0.contentMode = .scaleAspectFit
            $0.animatedItemSnapshotAtCurrentTime = snapshot
        }

        let snapshotView = dismissal.context.containerView.subviews
            .compactMap { $0 as? UIImageView }
            .first { $0.image === snapshot }

        XCTAssertNotNil(snapshotView, "the animated item was not replaced by its snapshot")
        XCTAssertEqual(snapshotView?.contentMode, .scaleAspectFill)
        XCTAssertNil(dismissal.mediaView.superview)

        waitForTransitionToLand()
    }

    // MARK: - Presenter's view after a dismissal

    /// A window in the app's scene, so UIKit runs real presentations in it.
    private func makePresentationWindow() throws -> (UIWindow, UIViewController) {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let root = UIViewController()
        window.rootViewController = root
        window.makeKeyAndVisible()

        return (window, root)
    }

    private func present(_ viewController: UIViewController, from presenter: UIViewController) {
        let presented = expectation(description: "presentation completes")
        presenter.present(viewController, animated: true) { presented.fulfill() }
        wait(for: [presented], timeout: 5)
    }

    /// Opens the viewer from a thumbnail in `presenter` and closes it again.
    private func presentAndDismissViewer(from presenter: UIViewController) {
        let thumbnail = UIView(frame: CGRect(x: 20, y: 100, width: 120, height: 90))
        thumbnail.backgroundColor = .red
        presenter.view.addSubview(thumbnail)

        let dataSource = ShapedSourceDataSource(originalView: thumbnail)
        let viewer = PagedMediaViewController(initialIndex: 1)
        viewer.pagedMediaDataSource = dataSource
        present(viewer, from: presenter)

        let dismissed = expectation(description: "dismissal completes")
        viewer.dismiss(animated: true) { dismissed.fulfill() }
        wait(for: [dismissed], timeout: 5)
    }

    func testDismissalLeavesAFullScreenPresentersViewInPlace() throws {
        let (window, root) = try makePresentationWindow()
        defer { window.isHidden = true }
        let superview = root.view.superview
        let frame = root.view.frame

        presentAndDismissViewer(from: root)

        XCTAssertTrue(root.view.superview === superview)
        XCTAssertTrue(root.view.window === window)
        XCTAssertEqual(root.view.frame, frame)
    }

    func testDismissalLeavesASheetPresentersViewInItsSheet() throws {
        let (window, root) = try makePresentationWindow()
        defer { window.isHidden = true }

        let sheet = UIViewController()
        sheet.modalPresentationStyle = .pageSheet
        present(sheet, from: root)
        let superview = sheet.view.superview
        let frame = sheet.view.frame

        presentAndDismissViewer(from: sheet)

        XCTAssertTrue(sheet.view.superview === superview, "the sheet's content was moved out of the sheet")
        XCTAssertTrue(sheet.view.window === window)
        XCTAssertEqual(sheet.view.frame, frame)
    }

    // MARK: - Released dismissal

    /// Drags a dismissal down by `fraction` of the way and lets go at rest, in a window that renders so the animations take their time.
    /// Returns how opaque the viewer still was when the transition completed.
    private func viewerOpacityWhenAReleasedDismissalCompletes(draggedTo fraction: CGFloat) throws -> Float? {
        let (window, presenter) = try makePresentationWindow()
        defer { window.isHidden = true }
        let thumbnail = makeThumbnail(contentMode: .scaleAspectFit)
        presenter.view.addSubview(thumbnail)

        let dataSource = SizedItemDataSource(originalView: thumbnail)
        let viewer = PagedMediaViewController(initialIndex: 1)
        viewer.pagedMediaDataSource = dataSource
        viewer.loadViewIfNeeded()

        let containerView = UIView(frame: window.bounds)
        window.addSubview(containerView)
        viewer.view.frame = containerView.bounds
        containerView.addSubview(viewer.view)
        viewer.view.layoutIfNeeded()

        let pan = ScriptedPanGestureRecognizer()
        pan.scriptedLocation = containerView.center
        let context = MockTransitionContext(containerView: containerView, from: viewer, to: presenter, isInteractive: true)
        var opacity: Float?
        context.onCompletion = { opacity = viewer.view.layer.presentation()?.opacity }
        let driver = PagedMediaTransitionDriver(transitionDirection: .dismissal, context: context, panGestureRecognizer: pan)

        pan.scriptedTranslation = CGPoint(x: 0, y: fraction * containerView.bounds.midY)
        pan.send(.changed)
        pan.send(.ended)
        waitForTransitionToLand()

        XCTAssertEqual(context.completedTransitions, [true])
        XCTAssertNotNil(driver)

        return opacity
    }

    func testDismissalReleasedHalfwayHasFadedOutWhenItCompletes() throws {
        let opacity = try XCTUnwrap(viewerOpacityWhenAReleasedDismissalCompletes(draggedTo: 0.5))

        XCTAssertLessThan(opacity, 0.05, "the viewer was cut off while still fading out")
    }

    func testDismissalReleasedLateHasFadedOutWhenItCompletes() throws {
        let opacity = try XCTUnwrap(viewerOpacityWhenAReleasedDismissalCompletes(draggedTo: 0.7))

        XCTAssertLessThan(opacity, 0.05, "the viewer was cut off while still fading out")
    }

    // MARK: - Transition image

    /// A viewer on one prepared item, laid out in a transition container the way UIKit hands it to the driver.
    private func makeViewer(
        of item: PagedMediaItem,
        in window: UIWindow,
        presentedBy presenter: UIViewController
    ) -> (viewer: PagedMediaViewController, dataSource: PreparedItemDataSource, containerView: UIView) {
        let thumbnail = makeThumbnail(contentMode: .scaleAspectFit)
        presenter.view.addSubview(thumbnail)

        let dataSource = PreparedItemDataSource(originalView: thumbnail, item: item)
        dataSourcesInUse.append(dataSource)
        let viewer = PagedMediaViewController(initialIndex: 0)
        viewer.pagedMediaDataSource = dataSource
        viewer.loadViewIfNeeded()

        let containerView = UIView(frame: window.bounds)
        window.addSubview(containerView)
        viewer.view.frame = containerView.bounds
        containerView.addSubview(viewer.view)
        viewer.view.layoutIfNeeded()

        return (viewer, dataSource, containerView)
    }

    func testDismissalOfASizedItemAsksForNoTransitionImage() {
        let (window, presenter) = makeTransitionWindow()
        let (viewer, dataSource, containerView) = makeViewer(of: SizedMediaItem(size: CGSize(width: 300, height: 200)),
                                                             in: window,
                                                             presentedBy: presenter)
        let context = MockTransitionContext(containerView: containerView, from: viewer, to: presenter, isInteractive: true)
        let driver = PagedMediaTransitionDriver(transitionDirection: .dismissal,
                                                context: context,
                                                panGestureRecognizer: UIPanGestureRecognizer())

        XCTAssertEqual(dataSource.transitionImageRequests, 0)

        driver.endInteraction()
        waitForTransitionToLand()
    }

    func testDismissalOfAnItemWithoutASizeTakesItsShapeFromTheTransitionImage() {
        let (window, presenter) = makeTransitionWindow()
        let (viewer, dataSource, containerView) = makeViewer(of: MockPagedMediaItem(), in: window, presentedBy: presenter)
        let context = MockTransitionContext(containerView: containerView, from: viewer, to: presenter, isInteractive: true)
        let driver = PagedMediaTransitionDriver(transitionDirection: .dismissal,
                                                context: context,
                                                panGestureRecognizer: UIPanGestureRecognizer())

        XCTAssertEqual(dataSource.transitionImageRequests, 1)

        driver.endInteraction()
        waitForTransitionToLand()
    }

    // MARK: - Item that is not ready

    /// Presents a viewer on `item` for real and returns the view the transition left over the media, if any.
    private func presentViewer(
        of item: SizedMediaItem,
        from presenter: UIViewController
    ) throws -> (mediaViewController: MediaViewController, cover: () -> UIView?) {
        let thumbnail = makeThumbnail(contentMode: .scaleAspectFit)
        presenter.view.addSubview(thumbnail)

        let transitionImage = UIGraphicsImageRenderer(size: CGSize(width: 60, height: 40)).image { _ in }
        let dataSource = PreparedItemDataSource(originalView: thumbnail, item: item)
        dataSource.transitionImage = transitionImage
        dataSourcesInUse.append(dataSource)
        let viewer = PagedMediaViewController(initialIndex: 0)
        viewer.pagedMediaDataSource = dataSource
        present(viewer, from: presenter)
        addTeardownBlock { @MainActor in
            presenter.dismiss(animated: false)
        }

        let mediaViewController = try XCTUnwrap(viewer.currentViewController)

        return (mediaViewController, {
            mediaViewController.view.subviews.first { ($0 as? UIImageView)?.image === transitionImage }
        })
    }

    func testPresentationKeepsItsImageOverAnItemUntilItIsReady() throws {
        let (window, root) = try makePresentationWindow()
        defer { window.isHidden = true }
        let item = SizedMediaItem(size: CGSize(width: 300, height: 200))
        item.isReadyForDisplay = false

        let (_, cover) = try presentViewer(of: item, from: root)

        XCTAssertNotNil(cover(), "the transition's image left before the item had its content on screen")

        item.isReadyForDisplay = true
        waitForTransitionToLand()

        XCTAssertNil(cover())
    }

    func testPresentationLeavesNoImageOverAReadyItem() throws {
        let (window, root) = try makePresentationWindow()
        defer { window.isHidden = true }

        let (_, cover) = try presentViewer(of: SizedMediaItem(size: CGSize(width: 300, height: 200)), from: root)

        XCTAssertNil(cover())
    }

    func testTakingTheMediaOutRemovesTheImageOverAnItemThatIsNotReady() throws {
        let (window, root) = try makePresentationWindow()
        defer { window.isHidden = true }
        let item = SizedMediaItem(size: CGSize(width: 300, height: 200))
        item.isReadyForDisplay = false

        let (mediaViewController, cover) = try presentViewer(of: item, from: root)
        _ = mediaViewController.detachMediaView()

        XCTAssertNil(cover())

        mediaViewController.attachMediaView()
    }

    // MARK: - Animated item on dismissal

    func testDismissalOfAnAnimatedItemWithoutASnapshotImageAnimatesASnapshotOfIt() throws {
        let (window, presenter) = try makePresentationWindow()
        defer { window.isHidden = true }
        let item = SizedMediaItem(size: CGSize(width: 300, height: 200))
        item.isAnimated = true
        let (viewer, _, containerView) = makeViewer(of: item, in: window, presentedBy: presenter)
        defer { containerView.removeFromSuperview() }

        // The snapshot is taken from what is on screen
        let rendered = expectation(description: "the item is on screen")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { rendered.fulfill() }
        wait(for: [rendered], timeout: 2)

        let context = MockTransitionContext(containerView: containerView, from: viewer, to: presenter, isInteractive: false)
        let driver = PagedMediaTransitionDriver(transitionDirection: .dismissal,
                                                context: context,
                                                panGestureRecognizer: UIPanGestureRecognizer())

        XCTAssertNil(item.superview, "the animated item was animated itself instead of a snapshot of it")
        XCTAssertNotNil(driver)

        waitForTransitionToLand()
    }

    // MARK: - Controls of an animated item

    private func makeItemWithControls() throws -> (item: MockPagedMediaItem, controlsView: UIView) {
        let item = MockPagedMediaItem(isAnimated: true, hasControls: true)

        return (item, try XCTUnwrap(item.animatedItemControlsView))
    }

    func testPresentationStartsWithTheControlsFadedOut() throws {
        let (window, presenter) = makeTransitionWindow()
        let (item, controlsView) = try makeItemWithControls()
        let (viewer, _, containerView) = makeViewer(of: item, in: window, presentedBy: presenter)
        viewer.view.removeFromSuperview()
        let context = MockTransitionContext(containerView: containerView, from: presenter, to: viewer, isInteractive: true)
        let driver = PagedMediaTransitionDriver(transitionDirection: .presentation,
                                                context: context,
                                                panGestureRecognizer: UIPanGestureRecognizer())

        XCTAssertEqual(controlsView.alpha, 0)
        XCTAssertFalse(controlsView.isHidden)
        XCTAssertNotNil(driver)
    }

    func testDismissalLeavesTheControlsInPlaceToFadeOut() throws {
        let (window, presenter) = makeTransitionWindow()
        let (item, controlsView) = try makeItemWithControls()
        let (viewer, _, containerView) = makeViewer(of: item, in: window, presentedBy: presenter)
        let context = MockTransitionContext(containerView: containerView, from: viewer, to: presenter, isInteractive: true)
        let driver = PagedMediaTransitionDriver(transitionDirection: .dismissal,
                                                context: context,
                                                panGestureRecognizer: UIPanGestureRecognizer())

        XCTAssertFalse(controlsView.isHidden, "the controls were taken away at once")
        XCTAssertEqual(controlsView.alpha, 1)

        driver.endInteraction()
        waitForTransitionToLand()

        XCTAssertEqual(context.completedTransitions, [false])
        XCTAssertFalse(controlsView.isHidden)
        XCTAssertEqual(controlsView.alpha, 1)
    }
}
