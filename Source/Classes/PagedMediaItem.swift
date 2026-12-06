//
//  PagedMediaItem.swift
//  Pods
//
//  Created by Gorjan Shukov on 20.9.25.
//

import UIKit

/// Media item to be presented in the PagedMediaViewController.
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

public extension PagedMediaItem {
    var animatedItemSnapshotAtCurrentTime: UIImage? { nil }
    var animatedItemControlsView: UIView? { nil }
    var isReadyForDisplay: Bool { true }
}
