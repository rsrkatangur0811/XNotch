import SwiftUI

enum Constants {
    // MARK: - Island Sizes
    static let compactSize = CGSize(width: 189, height: 32)
    static let nonNotchCompactSize = CGSize(width: 189, height: 32)
    static let hudExpandedWidth: CGFloat = 460
    static let expandedSize = CGSize(width: 500, height: 156)
    static let fullExpandedSize = CGSize(width: 658, height: 160)

    // MARK: - Window
    static let windowMaxWidth: CGFloat = 420
    static let windowMaxHeight: CGFloat = 260
    static let moduleCyclerGutterWidth: CGFloat = 52
    static let moduleCyclerButtonSize: CGFloat = 24
    static let expandedShadowBottomPadding: CGFloat = 40
    static let expandedNotchHeightBoost: CGFloat = 5
    static let expandedNotchShoulderRadiusBoost: CGFloat = 20
    static let compactNotchHorizontalInset: CGFloat = -2
    static let compactNotchHeightInset: CGFloat = 0
    static let compactNotchBottomCornerRadius: CGFloat = 14
    static let compactNotchMinimumWidth: CGFloat = 168
    static let compactNotchMinimumHeight: CGFloat = 32
    static let compactNotchVerticalOffset: CGFloat = 0
    static let compactMinimalSideExpansion: CGFloat = 44
    static let compactMinimalOuterContentInset: CGFloat = 14
    static let compactMinimalAlbumArtSize: CGFloat = 24
    static let compactMinimalHorizontalPadding: CGFloat = 22
    static let compactMinimalSafeSideMargin: CGFloat = 24
    static let compactTopInset: CGFloat = 0
    static let expandedTopInset: CGFloat = 0
    static let expandedToolbarTopInset: CGFloat = 6
    static let compactCornerRadius: CGFloat = 14
    static let expandedCornerRadius: CGFloat = 34
    static let fullExpandedCornerRadius: CGFloat = 34

    // MARK: - Animation Springs
    private static var speedMultiplier: Double {
        UserDefaults.standard.object(forKey: "appearance.animationSpeed") as? Double ?? 1.0
    }

    /// Primary shell/window morph. Carries the elasticity previously handled by openingOvershoot.
    static var islandMorph: Animation { .spring(response: 0.35, dampingFraction: 0.82).speed(speedMultiplier) }

    /// Compact retraction / hover off. Calm enough for the expanded shell to visibly collapse.
    static var islandDismiss: Animation { .spring(response: 0.44, dampingFraction: 0.92).speed(speedMultiplier) }
    
    /// Hovering expansion. Perfectly damped to avoid undershoot that would expose the physical notch.
    static var hoverMorph: Animation { .spring(response: 0.25, dampingFraction: 1.0).speed(speedMultiplier) }

    /// Content enters after the shell starts moving, like material revealing from inside the pill.
    static var contentReveal: Animation { .spring(response: 0.4, dampingFraction: 0.95).delay(0.06).speed(speedMultiplier) }

    /// Content gets out of the way with the shell instead of snapping away first.
    static var contentDismiss: Animation { .spring(response: 0.34, dampingFraction: 0.96).speed(speedMultiplier) }

    /// Module/tab content swaps inside a stable shell.
    static var contentSwap: Animation { .spring(response: 0.35, dampingFraction: 1.0).speed(speedMultiplier) }

    /// Button-only tactile feedback.
    static var microPress: Animation { .spring(response: 0.2, dampingFraction: 0.8).speed(speedMultiplier) }

    // MARK: - Phase Timings
    static let phaseExpandSettle: TimeInterval = 0.9
    static let phaseRetractSettle: TimeInterval = 0.72


    /// HUD and small UI affordances
    static var hudAppear: Animation { .spring(response: 0.30, dampingFraction: 0.88).speed(speedMultiplier) }
    static var hudSpring: Animation { islandMorph }

    static var hudDismiss: Animation { islandDismiss }
    static var progressBar: Animation { .easeInOut(duration: 0.15).speed(speedMultiplier) }

    // MARK: - Timing
    static let hudAutoDismissDelay: TimeInterval = 1.5
    static let hoverPeekDelay: TimeInterval = 0.3
    static let notificationDisplayDuration: TimeInterval = 2.0
    static let notificationHoverFullExpandWindow: TimeInterval = 10.0
    static let weatherRefreshInterval: TimeInterval = 1800 // 30 minutes

    // MARK: - Menu Bar
    static let menuBarIconName = "rectangle.on.rectangle.angled"
}
