# PagedMediaViewer

[![CI](https://github.com/sukov/PagedMediaViewer/actions/workflows/ci.yml/badge.svg)](https://github.com/sukov/PagedMediaViewer/actions/workflows/ci.yml)
[![Version](https://img.shields.io/github/v/release/sukov/PagedMediaViewer?style=flat&label=version)](https://github.com/sukov/PagedMediaViewer/releases/latest)
[![License](https://img.shields.io/cocoapods/l/PagedMediaViewer.svg?style=flat)](https://cocoapods.org/pods/PagedMediaViewer)
[![Language Swift](https://img.shields.io/badge/Language-Swift%205.6_6.2-orange.svg?style=flat)](https://swift.org)
[![Platform](https://img.shields.io/cocoapods/p/PagedMediaViewer.svg?style=flat)](https://cocoapods.org/pods/PagedMediaViewer)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-orange?style=flat)](https://www.swift.org/package-manager)

## Features

PagedMediaViewer is an elegant media display library, comparable to native Photos app, supporting both images and videos.

  - [x] Smooth thumbnail-to-fullscreen interactive transition with return animation
  - [x] UIKit and SwiftUI support
  - [x] Fullscreen display of any custom (media) view conforming to `PagedMediaItem` protocol
  - [x] Configurable header, footer, and playback controls
  - [x] Double tap & pinch to zoom with auto-hiding UI elements
  - [x] Adjustable presentation insets to allow underlying views to remain visible (e.g. promotional content)
  - [x] Comprehensive Unit & UI Test Coverage
  - [x] [Complete Documentation](https://sukov.github.io/PagedMediaViewer/)

## Demo

| Image transition | Video transition & zoom | Media items pagination |
|:---:|:---:|:---:|
|![1](https://github.com/user-attachments/assets/233f6227-7f1e-425a-8709-d6489281f35d)|![2](https://github.com/user-attachments/assets/936afb3a-9b76-4350-87ee-2d41106a350c)|![3](https://github.com/user-attachments/assets/2615ed42-f788-437a-8d5e-920a51597f02)|

The previews are from the example project. To run the example project, clone the repo, and run `pod install` from the Example directory first.

## Usage 

### Quick Start

```Swift
let viewer = PagedMediaViewController(initialIndex: index)
viewer.pagedMediaDataSource = self
viewer.pagedMediaDelegate = self // optional
present(viewer, animated: true)
```

Check [PagedMediaViewControllerExample.swift](Example/PagedMediaViewer/PagedMediaViewControllerExample.swift) `PagedMediaDataSource` and `PagedMediaDelegate` implementation from the Example project.

### PagedMediaItem protocol

Media item to be presented in the PagedMediaViewController.

```Swift
public protocol PagedMediaItem: UIView {
    /// Updates paused state depending on the transition status.
    var paused: Bool { get set }
    /// Whether the item is animated (video, gif, etc) or static (image, etc).
    var isAnimated: Bool { get }
    /// Used in the last part of the dismissal transition for animated items for smooth effect. Defaults to `nil`, which takes a snapshot of the item as it is displayed.
    var animatedItemSnapshotAtCurrentTime: UIImage? { get }
    /// Controls for play/pause and scrubbing.  Defaults to `nil`.
    var animatedItemControlsView: UIView? { get }
    /// Whether the item has its content on screen. The presentation transition keeps its image over the item until it does. Defaults to `true`.
    var isReadyForDisplay: Bool { get }
}
```

### PagedMediaDataSource protocol

Conform to `PagedMediaDataSource` to provide media items and customize their presentation.

```Swift
public protocol PagedMediaDataSource: AnyObject {
    /// Number of items to be presented.
    func numberOfItems(in pagedMediaViewController: PagedMediaViewController) -> Int
    /// Adds insets  on `PagedMediaViewController`'s view presentation frame. Defaults to `.zero`. Useful for preventing presentation over promotional content.
    func presentationViewInsets(for pagedMediaViewController: PagedMediaViewController) -> UIEdgeInsets
    /// Provides the media item view for the given index.
    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, pagedMediaViewForItemAt index: Int) -> PagedMediaItem
    /// Provides the original view for the given index. Used for transition animations.
    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, originalViewForItemAt index: Int) -> UIView
    /// Optional method for providing the original position without a backing view, e.g. for SwiftUI. Defaults to the frame, corners and content mode of `originalViewForItemAt`.
    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, originalSourceForItemAt index: Int) -> PagedMediaSource
    /// Optional method for specifying the original image for the view or a snapshot. By default `PagedMediaTransitionDriver` will create a snapshot from the original view.
    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, transitionImageForItemAt index: Int) -> UIImage?
}
```

### PagedMediaSource

Original position of a media item, used by the presentation and dismissal transitions. By default it is created from `originalViewForItemAt`. Return your own from `originalSourceForItemAt` when there is no backing view or the view's shape differs from what is displayed.

```Swift
public struct PagedMediaSource {
    /// Frame of the item in window coordinates.
    public let frameInWindow: CGRect
    /// Corner radius the item is displayed with. The transition rounds the media to it at the source end. Defaults to `0`.
    public let cornerRadius: CGFloat
    /// Corners `cornerRadius` applies to. Defaults to all corners.
    public let maskedCorners: CACornerMask
    /// How the item fills its frame. `.scaleAspectFill` keeps a cropped thumbnail cropped at the source end of the transition. Defaults to `.scaleAspectFit`.
    public let contentMode: UIView.ContentMode
    /// Hides the item while the transition animates it and reveals it once done.
    public let setHidden: (Bool) -> Void
}
```

- On dismissal the media item takes the source's `contentMode`, so closing into a cropped thumbnail needs a media item that honours `contentMode`, e.g. a `UIImageView`.
- The presenting view controller stays in place while the viewer is shown, so it gets no `viewWillAppear` / `viewDidAppear` when the viewer closes. Use `didDismissToOriginalViewAt` instead.

### PagedMediaDelegate protocol

Optional: Conform to `PagedMediaDelegate` for transition and item change events.

```Swift
public protocol PagedMediaDelegate: AnyObject {
    /// Called just before the transition to a new item begins. Useful for centering table/collection view items behind the scenes for proper transition animation.
    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, willTransitionTo index: Int)
    /// Called after the transition to a new item is completed.
    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, didTransitionTo toIndex: Int, fromIndex: Int)
    /// Called just before the transition ends. Perfect time to unpause the original view at index.
    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController,
                                     willDismissToOriginalViewAt index: Int,
                                     fromPagedMediaItem mediaItem: PagedMediaItem)
    /// Optional method called after the dismissal transition ends. Perfect time to resume the original view at index.
    func pagedMediaViewController(_ pagedMediaViewController: PagedMediaViewController, didDismissToOriginalViewAt index: Int)
}
```

### SwiftUI

Present the viewer from any SwiftUI hierarchy, lazy containers included. Check [SwiftUIGalleryExample.swift](Example/PagedMediaViewer/SwiftUIGalleryExample.swift) from the Example project.

```Swift
ScrollView {
    LazyVGrid(columns: columns) {
        ForEach(items) { item in
            Thumbnail(item: item)
                .pagedMediaSource(id: item.id)
                .onTapGesture { openedID = item.id }
        }
    }
    .scrollTargetLayout()
}
.scrollPosition(id: $scrollID, anchor: .center)
.pagedMediaViewer(selection: $openedID, items: items, recenter: $scrollID) { item in
    FullScreenMediaView(item: item)
}
```

- `pagedMediaSource(id:)` registers the frame of the displayed media, so transitions keep working after a lazy container discards its view.
- `recenter` takes the `scrollPosition(id:)` binding and keeps the current item laid out while paging.
- For videos, provide `transitionImage` with a frame from the player and hand playback back in `onWillDismiss` / `onDidDismiss`.
- Requires iOS 14.0+, `scrollPosition(id:)` requires iOS 17.0+.

## Requirements

- iOS 13.0+
- Xcode 13.3+
- Swift 5.6+


## Installation

### Swift Package Manager

The [Swift Package Manager](https://swift.org/package-manager/) is a tool for automating the distribution of Swift code and is integrated into the `swift` compiler. 

Once you have your Swift package set up, adding `PagedMediaViewer` as a dependency is as easy as adding it to the `dependencies` value of your `Package.swift`.

```swift
dependencies: [
    .package(url: "https://github.com/sukov/PagedMediaViewer.git", .upToNextMajor(from: "1.2.0"))
]
```

### CocoaPods

CocoaPods Trunk is read-only since December 2nd 2026, so 1.1.0 is the last version published there. Newer versions are installed by tag in your `Podfile`:

```ruby
pod 'PagedMediaViewer', :git => 'https://github.com/sukov/PagedMediaViewer.git', :tag => '1.2.0'
```

## Author

sukov, gorjan.shukov@gmail.com

## License

PagedMediaViewer is available under the MIT license. See the LICENSE file for more info.
