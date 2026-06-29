import Combine
import SwiftUI
import AppKit

struct NowPlayingNamespaceKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

extension EnvironmentValues {
    var nowPlayingNamespace: Namespace.ID? {
        get { self[NowPlayingNamespaceKey.self] }
        set { self[NowPlayingNamespaceKey.self] = newValue }
    }
}

extension View {
    @ViewBuilder
    func ifLet<V, T>(_ value: T?, @ViewBuilder _ content: (Self, T) -> V) -> some View where V: View {
        if let value = value {
            content(self, value)
        } else {
            self
        }
    }
}

// MARK: - Temperature Unit
enum TemperatureUnit: String {
    case celsius
    case fahrenheit
}

enum WeatherMetric: String, CaseIterable, Identifiable {
    case temperature
    case aqi
    case wind
    case humidity
    case uv
    case feelsLike
    case highLow
    
    var id: String { rawValue }
    var title: String {
        switch self {
        case .temperature: return "Temperature"
        case .aqi: return "AQI"
        case .wind: return "Wind Speed"
        case .humidity: return "Humidity"
        case .uv: return "UV Index"
        case .feelsLike: return "Feels Like"
        case .highLow: return "High/Low"
        }
    }
}

// MARK: - Island State
enum IslandState: Equatable {
    case compact
    case expanded
    case fullExpanded
}

enum IslandAnimationPhase {
    case idleCompact
    case expanding
    case expandedInteractive
    case fullExpanding
    case fullInteractive
    case dismissing
}

enum LiquidGlassIntensity: String, CaseIterable, Identifiable {
    case system
    case clear
    case regular

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .clear: return "Clear"
        case .regular: return "Regular"
        }
    }
}


// MARK: - Module Type
enum ModuleType: String, CaseIterable, Identifiable {
    case nowPlaying
    case volumeHUD
    case battery
    case shelf
    case connectivity
    case calendar
    case weather
    case notifications
    case teleprompter
    case windowManager
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .nowPlaying: return "Now Playing"
        case .volumeHUD: return "Volume"
        case .battery: return "Battery"
        case .shelf: return "Shelf"
        case .connectivity: return "Connectivity"
        case .calendar: return "Calendar"
        case .weather: return "Weather"
        case .notifications: return "Notifications"
        case .teleprompter: return "Teleprompter"
        case .windowManager: return "Window Manager"
        }
    }

    var iconName: String {
        switch self {
        case .nowPlaying: return "music.note"
        case .volumeHUD: return "speaker.wave.2.fill"
        case .battery: return "battery.100"
        case .shelf: return "square.stack.3d.up.fill"
        case .connectivity: return "wifi"
        case .calendar: return "calendar"
        case .weather: return "cloud.sun.fill"
        case .notifications: return "bell.fill"
        case .teleprompter: return "scroll"
        case .windowManager: return "macwindow"
        }
    }

    @MainActor
    var iconImage: NSImage? {
        return nil // Placeholder or actual implementation if needed
    }
}

enum NotchHapticIntensity: Int, CaseIterable, Identifiable {
    case off = 0
    case subtle = 1
    case medium = 2
    case strong = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .off: return "Off"
        case .subtle: return "Subtle"
        case .medium: return "Medium"
        case .strong: return "Strong"
        }
    }

    var feedbackSequence: [(delay: TimeInterval, pattern: NSHapticFeedbackManager.FeedbackPattern)] {
        switch self {
        case .off:
            return []
        case .subtle:
            return [(delay: 0, pattern: .generic)]
        case .medium:
            return [(delay: 0, pattern: .alignment)]
        case .strong:
            return [(delay: 0, pattern: .levelChange)]
        }
    }
}

@MainActor
enum HapticFeedbackController {
    private static var pendingWorkItems: [UUID: DispatchWorkItem] = [:]

    static func play(sequence: [(delay: TimeInterval, pattern: NSHapticFeedbackManager.FeedbackPattern)], cancelPending: Bool = true) {
        guard !sequence.isEmpty else { return }

        if cancelPending {
            cancelPendingFeedback()
        }

        for feedback in sequence {
            schedule(pattern: feedback.pattern, after: feedback.delay)
        }
    }

    static func play(named type: String) {
        let soundName: String?
        let sequence: [(delay: TimeInterval, pattern: NSHapticFeedbackManager.FeedbackPattern)]

        switch type {
        case "success":
            soundName = "Glass"
            sequence = [
                (delay: 0, pattern: .alignment),
                (delay: 0.045, pattern: .generic)
            ]
        case "warning":
            soundName = "Funk"
            sequence = [
                (delay: 0, pattern: .levelChange),
                (delay: 0.05, pattern: .alignment)
            ]
        case "error":
            soundName = "Basso"
            sequence = [
                (delay: 0, pattern: .levelChange),
                (delay: 0.06, pattern: .levelChange)
            ]
        case "selection":
            soundName = "Pop"
            sequence = [(delay: 0, pattern: .generic)]
        default:
            sequence = [(delay: 0, pattern: .generic)]
        }

        play(sequence: sequence, cancelPending: false)
    }

    private static func schedule(pattern: NSHapticFeedbackManager.FeedbackPattern, after delay: TimeInterval) {
        let workItemID = UUID()
        var workItem: DispatchWorkItem!
        workItem = DispatchWorkItem {
            pendingWorkItems.removeValue(forKey: workItemID)
            guard !workItem.isCancelled else { return }
            
            // Perform actual hardware haptic trigger on background thread to prevent animation stutter
            DispatchQueue.global(qos: .userInitiated).async {
                NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
            }
        }

        pendingWorkItems[workItemID] = workItem

        if delay <= 0 {
            DispatchQueue.main.async(execute: workItem)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        }
    }

    private static func cancelPendingFeedback() {
        pendingWorkItems.values.forEach { $0.cancel() }
        pendingWorkItems.removeAll()
    }
}

// MARK: - Compact HUD Type
enum CompactHUDType: Equatable {
    case volume
    case brightness
}

enum FullExpandedTab: Hashable, Identifiable {
    case home
    case module(ModuleType)

    var id: String {
        switch self {
        case .home:
            return "home"
        case .module(let module):
            return "module.\(module.rawValue)"
        }
    }

    @MainActor
    var iconName: String {
        switch self {
        case .home:
            return "house.fill"
        case .module(let module):
            return module.iconName
        }
    }

    @MainActor
    var iconImage: NSImage? {
        switch self {
        case .home:
            return nil // Fallback to iconName (house.fill)
        case .module(let module):
            return module.iconImage
        }
    }

    @MainActor
    var title: String {
        switch self {
        case .home:
            return "Home"
        case .module(let module):
            return module.displayName
        }
    }
}

// MARK: - App State
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    /// Called from didSet so the window can resize while still inside
    /// the withAnimation block. No GeometryReader exists, so the resize
    /// is invisible to SwiftUI — the surface stays centered on the notch.
    var didChangeState: ((_ from: IslandState, _ to: IslandState) -> Void)?
    var didCompleteRetraction: (() -> Void)?
    var didCompleteUnhover: (() -> Void)?
    @Published var currentState: IslandState = .compact {
        didSet {
            if oldValue != currentState {
                didChangeState?(oldValue, currentState)
            }
            handleStateTransition(from: oldValue, to: currentState)
        }
    }
    /// Monotonically increasing ID that changes every time the island
    /// expands. Used as a SwiftUI `.id()` to force a fresh view identity
    /// so that lingering removal transitions from a previous expansion
    /// don't overlap with the new insertion.
    @Published var expandSessionID: UInt64 = 0
    @Published var activeModule: ModuleType? = nil

    /// Temporarily active when a track boundary is crossed
    @Published var showTrackChangeAlert: Bool = false
    private var trackChangeAlertWorkItem: DispatchWorkItem?
    @Published var fullExpandedSelectedTab: FullExpandedTab = .home
    @Published var isHovering: Bool = false
    @Published var disableTabSwipe: Bool = false
    @Published var compactHUDType: CompactHUDType? = nil
    @Published var compactHUDIsDismissing: Bool = false
    @Published var compactHUDValue: Float = 0
    private var compactHUDDismissWorkItem: DispatchWorkItem?
    @Published private(set) var isShelfDragActive = false
    @Published var animationPhase: IslandAnimationPhase = .idleCompact
    private var phaseSettleWorkItem: DispatchWorkItem?
    /// Set by IslandWindowController during overshoot animations to prevent
    /// hover-triggered dismiss from firing while the window frame is resizing.
    var suppressDismissScheduling: Bool = false
    @Published private(set) var presentationScreenFrame: NSRect = .zero
    @Published private(set) var presentationHasNotch: Bool = false
    @Published private(set) var presentationNotchRect: NSRect? = nil
    // Module enabled states (persisted via UserDefaults)
    @AppStorage("module.nowPlaying.enabled") var nowPlayingEnabled = true
    @AppStorage("module.volumeHUD.enabled") var volumeHUDEnabled = true
    @AppStorage("module.battery.enabled") var batteryEnabled = true
    @AppStorage("module.shelf.enabled") var shelfEnabled = true
    @AppStorage("module.connectivity.enabled") var connectivityEnabled = true
    @AppStorage("module.calendar.enabled") var calendarEnabled = true
    @AppStorage("module.weather.enabled") var weatherEnabled = true
    @AppStorage("module.weather.temperatureUnit") var temperatureUnit: TemperatureUnit = .celsius
    @AppStorage("module.weather.primaryMetric") var weatherPrimaryMetric: WeatherMetric = .temperature
    @AppStorage("module.notifications.enabled") var notificationsEnabled = true
    @AppStorage("module.teleprompter.enabled") var teleprompterEnabled = false
    @AppStorage("module.windowManager.enabled") var windowManagerEnabled = true
    @AppStorage("module.shelf.autoOpenOnDrop") var shelfAutoOpenOnDrop = true
    @AppStorage("module.shelf.defaultToShelf") var shelfDefaultToShelf = false

    // Appearance settings
    @AppStorage("appearance.cornerRadius") var cornerRadius: Double = 14.0
    @AppStorage("appearance.idleOpacity") var idleOpacity: Double = 1.0
    @AppStorage("appearance.animationSpeed") var animationSpeed: Double = 1.0
    @AppStorage("appearance.liquidGlassIntensity") var liquidGlassIntensity = LiquidGlassIntensity.system.rawValue

    // Staging and interaction refinements
    @Published var hoverProximity: CGFloat = 0.0
    @Published var contentTransitionDirection: CGFloat = 0.0

    // General settings
    @AppStorage("general.showMenuBarIcon") var showMenuBarIcon = true
    @AppStorage("general.showOnAllSpaces") var showOnAllSpaces = true
    @AppStorage("general.launchAtLogin") var launchAtLogin = false
    @AppStorage("general.showInScreenRecordings") var showInScreenRecordings = false
    @AppStorage("general.expandedAutoDismissDelay") var expandedAutoDismissDelay: Double = 1.0
    @AppStorage("general.notchHapticIntensity") var notchHapticIntensity = NotchHapticIntensity.medium.rawValue
    @AppStorage(QuitHotkeyGuard.defaultsKey) var allowQuitHotkey = true
    @AppStorage("general.lockFullExpandedInPlace") var lockFullExpandedInPlace = false
    @AppStorage("general.hideSideSlots") var hideSideSlots = false
    @AppStorage("general.hideOnFullscreen") var hideOnFullscreen = false
    /// User-chosen display for the island. Empty string == "Automatic"
    /// (original fallback chain: panel.screen → cursor → primary).
    @AppStorage("general.displayIdentifier") var displayIdentifier: String = ""
    /// Trackpad two-finger and drag swipes on the island surface (cycle modules, expand/dismiss).
    @AppStorage("general.islandSurfaceSwipeEnabled") var islandSurfaceSwipeEnabled = true
    @AppStorage("onboarding.completed") var onboardingCompleted = false
    @AppStorage("debug.alwaysShowOnboarding") var debugAlwaysShowOnboarding = false

    private var autoDismissWorkItem: DispatchWorkItem?
    private var fullExpandedDismissWorkItem: DispatchWorkItem?
    private var hoverActivationWorkItem: DispatchWorkItem?
    private var systemEmojiInteractionWorkItem: DispatchWorkItem?
    private var systemEmojiInteractionExpiry: Date?
    private var lastNotchEntryHapticDate: Date = .distantPast
    private init() {}

    // MARK: - Phase Coordination

    private func setPhase(_ phase: IslandAnimationPhase, settleDelay: TimeInterval? = nil, settledPhase: IslandAnimationPhase? = nil) {
        animationPhase = phase
        phaseSettleWorkItem?.cancel()
        phaseSettleWorkItem = nil

        if let delay = settleDelay, let nextPhase = settledPhase {
            let work = DispatchWorkItem { [weak self] in
                self?.animationPhase = nextPhase
            }
            phaseSettleWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }
    }

    // MARK: - State Transitions

    func toggleExpansion() {
        switch currentState {
        case .compact:
            open()
        case .expanded:
            withAnimation(Constants.islandMorph) {
                currentState = .fullExpanded
            }
        case .fullExpanded:
            dismiss()
        }
    }

    func expand() {
        guard currentState == .compact else { return }
        expandSessionID &+= 1
        contentTransitionDirection = 0

        if notchHapticIntensity != NotchHapticIntensity.off.rawValue {
            HapticFeedbackController.play(named: "selection")
        }

        setPhase(.expanding, settleDelay: Constants.phaseExpandSettle, settledPhase: .expandedInteractive)
        withAnimation(Constants.islandMorph) {
            currentState = .expanded
        }
    }

    func open() {
        guard currentState != .fullExpanded else { return }
        if currentState == .compact {
            expandSessionID &+= 1
            contentTransitionDirection = 0
            if notchHapticIntensity != NotchHapticIntensity.off.rawValue {
                HapticFeedbackController.play(named: "selection")
            }
        }
        prepareFullExpandedPresentation(prefersHome: currentState == .compact)
        cancelAutoDismiss()
        cancelFullExpandedDismiss()

        setPhase(.fullExpanding, settleDelay: Constants.phaseExpandSettle, settledPhase: .fullInteractive)
        withAnimation(Constants.islandMorph) {
            currentState = .fullExpanded
        }
    }

    func fullyExpand() {
        prepareFullExpandedPresentation(prefersHome: false)
        contentTransitionDirection = 0
        setPhase(.fullExpanding, settleDelay: Constants.phaseExpandSettle, settledPhase: .fullInteractive)
        withAnimation(Constants.islandMorph) {
            currentState = .fullExpanded
        }
    }

    func dismiss() {
        if isShelfDragActive {
            cancelAutoDismiss()
            cancelFullExpandedDismiss()
            cancelHoverActivation()
            return
        }
        if currentState == .fullExpanded, lockFullExpandedInPlace {
            cancelFullExpandedDismiss()
            return
        }
        cancelAutoDismiss()
        cancelFullExpandedDismiss()
        cancelHoverActivation()
        endSystemEmojiInteraction()
        
        setPhase(.dismissing, settleDelay: Constants.phaseRetractSettle, settledPhase: .idleCompact)
        withAnimation(Constants.islandDismiss) {
            isHovering = false
            currentState = .compact
        } completion: {
            if self.notchHapticIntensity != NotchHapticIntensity.off.rawValue {
                HapticFeedbackController.play(named: "success")
            }
            self.didCompleteRetraction?()
        }
    }

    func handleHoverChange(_ hovering: Bool) {
        let wasHovering = isHovering
        let startingState = currentState

        if isShelfDragActive {
            withAnimation(Constants.hoverMorph) {
                isHovering = hovering
            }
            cancelAutoDismiss()
            cancelFullExpandedDismiss()
            cancelHoverActivation()
            return
        }

        if hovering {
            withAnimation(Constants.hoverMorph) {
                isHovering = hovering
            }

            if !wasHovering {
                performNotchEntryHapticIfNeeded()
            }

            cancelAutoDismiss()
            cancelFullExpandedDismiss()
            cancelTrackChangeAlertDismissal()

            if isSystemEmojiInteractionActive {
                cancelHoverActivation()
                return
            }

            if currentState != .fullExpanded {
                scheduleHoverActivation(wasHovering: wasHovering)
                
                // Show track info on hover if a track is present
                if !NowPlayingManager.shared.title.isEmpty {
                    withAnimation(Constants.hoverMorph) {
                        showTrackChangeAlert = true
                    }
                }
            } else {
                cancelHoverActivation()
            }
        } else {
            cancelHoverActivation()
            
            if showTrackChangeAlert {
                cancelTrackChangeAlertDismissal()
                withAnimation(Constants.hoverMorph) {
                    showTrackChangeAlert = false
                }
            }

            if isSystemEmojiInteractionActive {
                withAnimation(Constants.hoverMorph) {
                    isHovering = hovering
                } completion: {
                    if startingState == .compact {
                        self.didCompleteUnhover?()
                    }
                }
                return
            }

            // Don't schedule dismiss during overshoot window-resize animations —
            // onHover can glitch as tracking areas recalculate.
            guard !suppressDismissScheduling else {
                withAnimation(Constants.hoverMorph) {
                    isHovering = hovering
                }
                return
            }

            if currentState == .expanded {
                // Call dismiss() directly so isHovering + currentState
                // change in a single animation transaction — this makes
                // content fade and shape retraction truly simultaneous.
                if activeBuiltInModule == .windowManager {
                    // Don't dismiss window manager on hover-out — the user
                    // needs time to select a zone after releasing the drag.
                    withAnimation(Constants.hoverMorph) {
                        isHovering = hovering
                    }
                } else {
                    dismiss()
                }
            } else if currentState == .fullExpanded {
                if activeBuiltInModule == .windowManager {
                    withAnimation(Constants.hoverMorph) {
                        isHovering = hovering
                    }
                } else {
                    dismiss()
                }
            } else {
                // Already compact — just animate the hover change
                withAnimation(Constants.hoverMorph) {
                    isHovering = hovering
                } completion: {
                    if startingState == .compact {
                        self.didCompleteUnhover?()
                    }
                }
                
            }

        }
    }
    
    // MARK: - Track Change Alerts

    func triggerTrackChangeAlert() {
        cancelTrackChangeAlertDismissal()
        
        // Don't show alert if the user is already actively previewing the full or expanded island state
        guard currentState == .compact else { return }

        // Start alert
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            showTrackChangeAlert = true
        }

        if !isHovering {
            scheduleTrackChangeAlertDismissal()
        }
    }

    private func cancelTrackChangeAlertDismissal() {
        trackChangeAlertWorkItem?.cancel()
        trackChangeAlertWorkItem = nil
    }

    private func scheduleTrackChangeAlertDismissal(delay: TimeInterval = 3.5) {
        cancelTrackChangeAlertDismissal()
        let workItem = DispatchWorkItem { [weak self] in
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                self?.showTrackChangeAlert = false
            }
        }
        trackChangeAlertWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    // MARK: - Compact HUD

    func showCompactHUD(_ type: CompactHUDType) {
        compactHUDDismissWorkItem?.cancel()

        let value: Float
        switch type {
        case .volume:
            value = VolumeManager.shared.volume
        case .brightness:
            value = BrightnessManager.shared.brightness
        }

        withAnimation(Constants.hudSpring) {
            compactHUDIsDismissing = false
            compactHUDType = type
            compactHUDValue = value
        }

        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.12)) {
                self?.compactHUDIsDismissing = true
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                guard self?.compactHUDIsDismissing == true else { return }
                withAnimation(Constants.hudSpring) {
                    self?.compactHUDType = nil
                    self?.compactHUDIsDismissing = false
                }
            }
        }
        compactHUDDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Constants.hudAutoDismissDelay, execute: work)
    }

    // MARK: - Layout Measurements



    func showHUD(module: ModuleType, autoDismiss: Bool = true, autoDismissDelay: TimeInterval? = nil) {
        if !isModuleEnabled(module) {
            return
        }

        if shouldDirectlyOpenNotificationsOnHover(for: module) {
            presentNotificationsFullExpanded()
            return
        }

        cancelAutoDismiss()

        contentTransitionDirection = 0
        
        let isExpanding = currentState == .compact
        if isExpanding {
            setPhase(.expanding, settleDelay: Constants.phaseExpandSettle, settledPhase: .expandedInteractive)
        }
        
        withAnimation(Constants.hudAppear) {
            activeModule = module
            if isExpanding {
                // Clear any active compact HUD before expanding
                compactHUDType = nil
                compactHUDDismissWorkItem?.cancel()
                currentState = .expanded
            }
        }

        if autoDismiss {
            scheduleAutoDismiss(after: autoDismissDelay)
        } else {
            cancelAutoDismiss()
        }
    }

    func scheduleAutoDismiss(after delayOverride: TimeInterval? = nil) {
        cancelAutoDismiss()
        guard !isShelfDragActive else { return }
        guard !isSystemEmojiInteractionActive else { return }
        let delay = delayOverride ?? expandedAutoDismissDelay
        
        let workItem = DispatchWorkItem { [weak self] in
            self?.dismiss()
        }
        autoDismissWorkItem = workItem
        
        if delay > 0 {
            DispatchQueue.main.asyncAfter(
                deadline: .now() + delay,
                execute: workItem
            )
        } else {
            DispatchQueue.main.async(execute: workItem)
        }
    }

    func cancelAutoDismiss() {
        autoDismissWorkItem?.cancel()
        autoDismissWorkItem = nil
    }

    func scheduleFullExpandedDismiss(after delayOverride: TimeInterval? = nil) {
        cancelFullExpandedDismiss()
        guard !isShelfDragActive else { return }
        guard !(currentState == .fullExpanded && lockFullExpandedInPlace) else { return }
        guard !isSystemEmojiInteractionActive else { return }
        let delay = delayOverride ?? expandedAutoDismissDelay
        
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, self.currentState == .fullExpanded, !self.isHovering else { return }
            self.dismiss()
        }
        fullExpandedDismissWorkItem = workItem
        
        if delay > 0 {
            DispatchQueue.main.asyncAfter(
                deadline: .now() + delay,
                execute: workItem
            )
        } else {
            DispatchQueue.main.async(execute: workItem)
        }
    }

    func cancelFullExpandedDismiss() {
        fullExpandedDismissWorkItem?.cancel()
        fullExpandedDismissWorkItem = nil
    }

    func toggleFullExpandedLock() {
        lockFullExpandedInPlace.toggle()

        if lockFullExpandedInPlace {
            cancelFullExpandedDismiss()
            return
        }

        guard currentState == .fullExpanded,
              !isHovering,
              !suppressDismissScheduling,
              !isShelfDragActive,
              !isSystemEmojiInteractionActive else {
            return
        }

        scheduleFullExpandedDismiss()
    }

    func cancelHoverActivation() {
        hoverActivationWorkItem?.cancel()
        hoverActivationWorkItem = nil
    }

    var isSystemEmojiInteractionActive: Bool {
        guard let expiry = systemEmojiInteractionExpiry else { return false }
        return expiry > Date()
    }

    func beginSystemEmojiInteraction(timeout: TimeInterval = 12) {
        cancelAutoDismiss()
        cancelFullExpandedDismiss()

        let expiry = Date().addingTimeInterval(timeout)
        systemEmojiInteractionExpiry = expiry
        systemEmojiInteractionWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.systemEmojiInteractionExpiry = nil
            self.systemEmojiInteractionWorkItem = nil

            guard !self.isHovering else { return }
            if self.currentState == .expanded {
                self.scheduleAutoDismiss()
            } else if self.currentState == .fullExpanded {
                self.scheduleFullExpandedDismiss()
            }
        }

        systemEmojiInteractionWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: workItem)
    }

    func beginCompactControlInteraction(timeout: TimeInterval = 1.2) {
        beginSystemEmojiInteraction(timeout: timeout)
    }

    func endSystemEmojiInteraction() {
        systemEmojiInteractionWorkItem?.cancel()
        systemEmojiInteractionWorkItem = nil
        systemEmojiInteractionExpiry = nil
    }

    func updatePresentationContext(screen: NSScreen?) {
        guard let screen else {
            presentationScreenFrame = .zero
            presentationHasNotch = false
            presentationNotchRect = nil
            return
        }

        presentationScreenFrame = screen.frame
        presentationHasNotch = ScreenDetector.hasNotch(screen: screen)
        presentationNotchRect = ScreenDetector.notchRect(screen: screen)
    }

    private func scheduleHoverActivation(wasHovering: Bool) {
        guard !wasHovering else { return }
        guard !isSystemEmojiInteractionActive else { return }

        cancelHoverActivation()

        let startingState = currentState
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, self.isHovering, self.currentState != .fullExpanded else { return }

            if self.shouldHoverExpandNotifications(from: startingState) {
                self.presentNotificationsFullExpanded()
                return
            }

            if startingState == .compact {
                // Do not auto-expand when hovering. Bulge handles hover states.
                return
            }

            self.open()
        }

        hoverActivationWorkItem = workItem
        DispatchQueue.main.asyncAfter(
            deadline: .now() + Constants.hoverPeekDelay,
            execute: workItem
        )
    }

    private func shouldHoverExpandNotifications(from startingState: IslandState) -> Bool {
        guard startingState == .compact || startingState == .expanded,
              activeBuiltInModule == .notifications,
              hasFreshNotificationForHover else {
            return false
        }
        return true
    }

    private func shouldDirectlyOpenNotificationsOnHover(for module: ModuleType) -> Bool {
        guard currentState != .fullExpanded,
              isHover,
              module == .notifications,
              hasFreshNotificationForHover else {
            return false
        }

        return true
    }

    private var hasFreshNotificationForHover: Bool {
        guard let notification = NotificationManager.shared.latestNotification else {
            return false
        }

        return Date().timeIntervalSince(notification.timestamp) <= Constants.notificationHoverFullExpandWindow
    }

    private var isHover: Bool {
        isHovering
    }

    private func handleStateTransition(from oldValue: IslandState, to newValue: IslandState) {
        guard oldValue != newValue else { return }

        if newValue != .compact {
            showTrackChangeAlert = false
            cancelTrackChangeAlertDismissal()
        }

        switch newValue {
        case .expanded:
            cancelFullExpandedDismiss()
            if !suppressDismissScheduling && !isShelfDragActive {
                scheduleAutoDismiss()
            }
        case .compact, .fullExpanded:
            cancelAutoDismiss()
            if newValue == .compact {
                cancelFullExpandedDismiss()
            }
        }
    }

    // MARK: - Module Cycling

    func cycleModule(forward: Bool) {
        if currentState == .fullExpanded {
            cycleFullExpandedTab(forward: forward)
            return
        }

        let modules = availableModules
        guard !modules.isEmpty else { return }

        let nextModule: ModuleType
        if let activeModule, let index = modules.firstIndex(of: activeModule) {
            let nextIndex = forward
                ? modules.index(after: index) % modules.count
                : (index - 1 + modules.count) % modules.count
            nextModule = modules[nextIndex]
        } else if forward {
            nextModule = modules[0]
        } else {
            nextModule = modules[modules.count - 1]
        }

        contentTransitionDirection = forward ? -1 : 1
        withAnimation(Constants.contentSwap) {
            activeModule = nextModule
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.contentTransitionDirection = 0
        }
    }

    func setActiveModule(_ module: ModuleType) {
        if !isModuleEnabled(module) {
            return
        }
        contentTransitionDirection = 0
        withAnimation(Constants.contentSwap) {
            activeModule = module
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.contentTransitionDirection = 0
        }
    }

    func selectFullExpandedTab(_ tab: FullExpandedTab) {
        contentTransitionDirection = 0
        withAnimation(Constants.contentSwap) {
            fullExpandedSelectedTab = tab
        }

        updateShelfDefaultSelection(for: tab)

        if case .module(let module) = tab {
            setActiveModule(module)
        }
    }

    func showHomeTab() {
        contentTransitionDirection = 0
        withAnimation(Constants.contentSwap) {
            fullExpandedSelectedTab = .home
        }
        shelfDefaultToShelf = false
    }

    // MARK: - Module Status

    func isModuleEnabled(_ module: ModuleType) -> Bool {
        switch module {
        case .nowPlaying: return nowPlayingEnabled
        case .volumeHUD: return volumeHUDEnabled
        case .battery: return batteryEnabled
        case .shelf: return shelfEnabled
        case .connectivity: return connectivityEnabled
        case .calendar: return calendarEnabled
        case .weather: return weatherEnabled
        case .notifications: return notificationsEnabled
        case .teleprompter: return teleprompterEnabled
        case .windowManager: return windowManagerEnabled
        }
    }

    var activeBuiltInModule: ModuleType? {
        return activeModule
    }

    /// Returns `true` when an extension reports precedence 0, meaning it
    /// considers itself inactive (e.g. a paused Pomodoro timer) and should
    /// not take over the compact view or the default full-expanded tab.
    // removed isExtensionInactive

    private func isCyclableIslandModule(_ module: ModuleType) -> Bool {
        switch module {
        case .volumeHUD, .battery:
            return false
        default:
            return true
        }
    }

    var availableModules: [ModuleType] {
        return ModuleType.allCases
            .filter { $0 != .calendar && $0 != .weather && isCyclableIslandModule($0) && isModuleEnabled($0) }
    }

    var fullExpandedModules: [ModuleType] {
        return ModuleType.allCases
            .filter {
                guard $0 != .calendar, $0 != .weather else { return false }
                guard isCyclableIslandModule($0), supportsFullExpandedModule($0) else { return false }
                return isModuleEnabled($0)
            }
    }

    var fullExpandedTabs: [FullExpandedTab] {
        var tabs: [FullExpandedTab] = [.home]
        tabs.append(contentsOf: fullExpandedModules.map(FullExpandedTab.module))
        return tabs
    }

    var hasFullExpandedShoulderBarSpace: Bool {
        currentState == .fullExpanded && currentContentTopInset > 0 && fullExpandedShoulderGapWidth > 0
    }

    var fullExpandedShoulderGapWidth: CGFloat {
        guard currentState == .fullExpanded,
              let notch = currentNotchRect else {
            return 0
        }

        let minimumGap = notch.width + 20
        let maximumGap = max(160, currentContentSize.width * 0.42)
        return min(maximumGap, minimumGap)
    }

    var fullExpandedShoulderSectionWidth: CGFloat {
        max(0, (currentContentSize.width - fullExpandedShoulderGapWidth) / 2)
    }

    var compactPresentationModule: ModuleType? {
        let nowPlaying = NowPlayingManager.shared
        let hasCompactMediaCandidate = nowPlayingEnabled && (
            !nowPlaying.title.isEmpty ||
            nowPlaying.albumArt != nil ||
            !nowPlaying.sourceName.isEmpty
        )
        let mediaModule: ModuleType? = hasCompactMediaCandidate
            ? .nowPlaying
            : nil

        guard let activeModule else {
            return mediaModule
        }

        guard let mediaModule else {
            return activeModule
        }

        if activeModule == .nowPlaying {
            return activeModule
        }

        return mediaModule
    }

    var shouldUseMinimalCompactLayout: Bool {
        guard presentationHasNotch,
              !hideSideSlots,
              compactMinimalSideExpansion > 0,
              let module = compactPresentationModule else {
            return false
        }

        return supportsMinimalCompactLayout(module)
    }

    var compactMinimalCenterGapWidth: CGFloat {
        compactBaseSize.width
    }

    // MARK: - Size Helpers

    var currentSize: CGSize {
        size(for: currentState)
    }

    var currentContentSize: CGSize {
        contentSize(for: currentState)
    }

    func size(for state: IslandState) -> CGSize {
        let contentSize = self.contentSize(for: state)
        // On non-notch Macs the outward arch insets walls by the top
        // corner radius — widen the surface so the inner wall-to-wall
        // width matches the content frame.
        let archWidthBoost: CGFloat = usesOutwardTopCorners && !presentationHasNotch
            ? topCornerRadius(for: state) * 2
            : 0
        switch state {
        case .compact:
            return CGSize(
                width: contentSize.width + archWidthBoost,
                height: contentSize.height
            )
        case .expanded, .fullExpanded:
            return CGSize(
                width: contentSize.width + archWidthBoost,
                height: contentSize.height + contentTopInset(for: state)
            )
        }
    }

    /// Whether the compact view has room to show extra info (e.g. song title).
    var usesWideCompactLayout: Bool {
        !presentationHasNotch
    }

    func contentSize(for state: IslandState) -> CGSize {
        switch state {
        case .compact:
            let size: CGSize
            if compactHUDType != nil {
                size = CGSize(
                    width: Constants.hudExpandedWidth,
                    height: compactBaseSize.height
                )
            } else if usesWideCompactLayout {
                size = Constants.nonNotchCompactSize
            } else {
                let baseSize = compactBaseSize
                if shouldUseMinimalCompactLayout {
                    size = CGSize(
                        width: baseSize.width + (compactMinimalSideExpansion * 2),
                        height: baseSize.height
                    )
                } else {
                    size = CGSize(
                        width: baseSize.width,
                        height: hideSideSlots ? 32 : 34
                    )
                }
            }
            var finalSize = size
            
            if showTrackChangeAlert {
                finalSize.height += 24
            }
            
            if isHovering {
                finalSize.width += 24 + (24 * hoverProximity)
                finalSize.height += 4 + (4 * hoverProximity)
            }
            
            return finalSize
        case .expanded:
            var baseSize = Constants.expandedSize
            return baseSize
        case .fullExpanded:
            var base = Constants.fullExpandedSize
            if activeBuiltInModule == .windowManager {
                base = CGSize(width: 720, height: 240)
            }
            // On non-notch Macs the toolbar is inline (no shoulder area),
            // so it eats into content height. Add space for it.
            if usesOutwardTopCorners && !presentationHasNotch {
                return CGSize(width: base.width, height: base.height + 50)
            }
            return base
        }
    }

    var windowSize: CGSize {
        windowSize(for: currentState)
    }

    func windowSize(for state: IslandState) -> CGSize {
        let islandSize = size(for: state)
        switch state {
        case .compact:
            // Window must be exactly island-sized so the transparent area
            // outside the pill doesn't absorb clicks (see issue #1 / #15).
            // But when hovering, we add padding to accommodate the soft drop shadow.
            let paddingX: CGFloat = isHovering ? 64 : 0
            let paddingY: CGFloat = isHovering ? 48 : 0
            return CGSize(
                width: islandSize.width + paddingX,
                height: islandSize.height + paddingY
            )
        case .expanded, .fullExpanded:
            return CGSize(
                width: islandSize.width + (Constants.moduleCyclerGutterWidth * 2),
                height: islandSize.height + Constants.expandedShadowBottomPadding
            )
        }
    }

    var currentCornerRadius: CGFloat {
        switch currentState {
        case .compact: return currentBottomCornerRadius
        case .expanded: return Constants.expandedCornerRadius
        case .fullExpanded: return Constants.fullExpandedCornerRadius
        }
    }

    var currentTopLeadingCornerRadius: CGFloat {
        if shouldUseSquaredTopCorners {
            return notchedExpandedShoulderRadius
        }
        return currentTopCornerRadius
    }

    var currentTopTrailingCornerRadius: CGFloat {
        if shouldUseSquaredTopCorners {
            return notchedExpandedShoulderRadius
        }
        return currentTopCornerRadius
    }

    var currentBottomLeadingCornerRadius: CGFloat {
        currentBottomCornerRadius
    }

    var currentBottomTrailingCornerRadius: CGFloat {
        currentBottomCornerRadius
    }

    var currentTopCornerRadius: CGFloat {
        switch currentState {
        case .compact:
            if compactHUDType != nil {
                return Constants.expandedCornerRadius
            }
            return compactIslandMetrics?.bottomCornerRadius ?? CGFloat(cornerRadius)
        case .expanded:
            return Constants.expandedCornerRadius
        case .fullExpanded:
            return Constants.fullExpandedCornerRadius
        }
    }

    var currentBottomCornerRadius: CGFloat {
        switch currentState {
        case .compact:
            if compactHUDType != nil {
                return Constants.expandedCornerRadius
            }
            if showTrackChangeAlert {
                return Constants.expandedCornerRadius
            }
            return compactIslandMetrics?.bottomCornerRadius ?? CGFloat(cornerRadius)
        case .expanded:
            return Constants.expandedCornerRadius
        case .fullExpanded:
            return Constants.fullExpandedCornerRadius
        }
    }

    var currentTopCutoutWidth: CGFloat {
        0
    }

    var currentTopCutoutDepth: CGFloat {
        0
    }

    var currentTopCutoutCornerRadius: CGFloat {
        0
    }

    var currentContentTopInset: CGFloat {
        contentTopInset(for: currentState)
    }

    var currentContentFrameHeight: CGFloat {
        currentContentSize.height
    }

    var contentHorizontalPadding: CGFloat {
        switch currentState {
        case .compact:
            return 0
        case .expanded:
            return 26
        case .fullExpanded:
            return 32
        }
    }

    var contentTopPadding: CGFloat {
        switch currentState {
        case .compact:
            return 0
        case .expanded:
            return 8
        case .fullExpanded:
            if activeBuiltInModule == .windowManager {
                return 20
            }
            return hasFullExpandedShoulderBarSpace ? 4 : 12
        }
    }

    var contentBottomPadding: CGFloat {
        switch currentState {
        case .compact:
            return 0
        case .expanded:
            return 10
        case .fullExpanded:
            if activeBuiltInModule == .windowManager {
                return 20
            }
            return 14
        }
    }

    var expandedContentScale: CGFloat {
        guard currentState == .expanded, shouldUseSquaredTopCorners else {
            return 1
        }
        return 0.95
    }

    var expandedContentTopOffset: CGFloat {
        guard currentState == .expanded, shouldUseSquaredTopCorners else {
            return 0
        }
        return 4
    }

    private var compactBaseSize: CGSize {
        compactIslandMetrics?.size ?? Constants.compactSize
    }

    private var compactMinimalSideExpansion: CGFloat {
        guard let notch = presentationNotchRect,
              presentationScreenFrame != .zero else {
            return 0
        }

        let leftSideWidth = notch.minX - presentationScreenFrame.minX
        let rightSideWidth = presentationScreenFrame.maxX - notch.maxX
        let safeSideWidth = min(leftSideWidth, rightSideWidth) - Constants.compactMinimalSafeSideMargin

        guard safeSideWidth > 0 else {
            return 0
        }

        return min(Constants.compactMinimalSideExpansion, safeSideWidth)
    }

    private var compactIslandMetrics: ScreenDetector.CompactIslandMetrics? {
        guard let notch = presentationNotchRect else {
            return nil
        }

        let width = max(
            Constants.compactNotchMinimumWidth,
            notch.width - (Constants.compactNotchHorizontalInset * 2)
        )
        let height = max(
            Constants.compactNotchMinimumHeight,
            notch.height - Constants.compactNotchHeightInset
        )
        let bottomCornerRadius = min(height / 2, max(9, height * 0.36))

        return ScreenDetector.CompactIslandMetrics(
            size: CGSize(width: width, height: height),
            bottomCornerRadius: bottomCornerRadius
        )
    }

    var usesOutwardTopCorners: Bool {
        true
    }

    private var shouldUseSquaredTopCorners: Bool {
        shouldUseSquaredTopCorners(for: currentState)
    }

    func contentTopInset(for state: IslandState) -> CGFloat {
        guard shouldUseSquaredTopCorners(for: state), let notch = currentNotchRect else {
            return 0
        }
        return notch.height + Constants.expandedNotchHeightBoost
    }

    private func topCornerRadius(for state: IslandState) -> CGFloat {
        switch state {
        case .compact:
            let base = compactIslandMetrics?.bottomCornerRadius ?? CGFloat(cornerRadius)
            // Clamp to half the compact height (shape does the same internally).
            let height = contentSize(for: .compact).height
            return min(base, height / 2)
        case .expanded:
            return Constants.expandedCornerRadius
        case .fullExpanded:
            return Constants.fullExpandedCornerRadius
        }
    }

    private func shouldUseSquaredTopCorners(for state: IslandState) -> Bool {
        state != .compact && presentationHasNotch
    }

    private var notchedExpandedShoulderRadius: CGFloat {
        guard let notch = presentationNotchRect else {
            return currentTopCornerRadius
        }

        let targetRadius = (notch.height + Constants.expandedNotchShoulderRadiusBoost) / 2
        return min(currentBottomCornerRadius, max(Constants.compactNotchBottomCornerRadius, targetRadius))
    }

    private var currentNotchRect: NSRect? {
        presentationNotchRect
    }

    private func performNotchEntryHapticIfNeeded() {
        guard presentationHasNotch,
              currentState == .compact,
              Date().timeIntervalSince(lastNotchEntryHapticDate) > 0.6 else {
            return
        }

        let intensity = NotchHapticIntensity(rawValue: notchHapticIntensity) ?? .medium
        guard intensity != .off else { return }

        lastNotchEntryHapticDate = Date()
        HapticFeedbackController.play(sequence: intensity.feedbackSequence)
    }

    private func prepareFullExpandedPresentation(prefersHome: Bool) {
        let nextTab: FullExpandedTab

        if shouldDefaultToShelf {
            nextTab = .module(.shelf)
        } else if prefersHome {
            nextTab = .home
        } else if let activeModule, supportsFullExpandedModule(activeModule) {
            nextTab = .module(activeModule)
        } else {
            nextTab = .home
        }

        if fullExpandedSelectedTab != nextTab {
            fullExpandedSelectedTab = nextTab
        }

        if case .module(let module) = nextTab {
            activeModule = module
        }
    }

    private func cycleFullExpandedTab(forward: Bool) {
        let tabs = fullExpandedTabs
        guard !tabs.isEmpty else { return }

        let currentTab = tabs.contains(fullExpandedSelectedTab) ? fullExpandedSelectedTab : .home
        let currentIndex = tabs.firstIndex(of: currentTab) ?? 0
        let nextIndex = forward
            ? tabs.index(after: currentIndex) % tabs.count
            : (currentIndex - 1 + tabs.count) % tabs.count
        let nextTab = tabs[nextIndex]

        contentTransitionDirection = forward ? -1 : 1
        withAnimation(Constants.contentSwap) {
            fullExpandedSelectedTab = nextTab
            if case .module(let module) = nextTab {
                activeModule = module
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.contentTransitionDirection = 0
        }

        updateShelfDefaultSelection(for: nextTab)
    }

    private func supportsFullExpandedModule(_ module: ModuleType) -> Bool {
        switch module {
        case .nowPlaying, .connectivity:
            return false
        default:
            return true
        }
    }

    private func supportsMinimalCompactLayout(_ module: ModuleType) -> Bool {
        switch module {
        case .nowPlaying:
            return true
        default:
            return false
        }
    }

    func canPresentFullExpandedModule(_ module: ModuleType) -> Bool {
        switch module {
        case .battery, .shelf:
            return true
        default:
            return fullExpandedModules.contains(module)
        }
    }

    func presentShelfAfterDrop() {
        isShelfDragActive = false
        rememberShelfAsDefault()
        guard shelfEnabled, shelfAutoOpenOnDrop else { return }

        cancelAutoDismiss()
        cancelFullExpandedDismiss()
        activeModule = .shelf
        fullExpandedSelectedTab = .module(.shelf)

        let targetState: IslandState = .fullExpanded
        let isExpanding = currentState == .compact
        if isExpanding {
            setPhase(.fullExpanding, settleDelay: Constants.phaseExpandSettle, settledPhase: .fullInteractive)
        }
        withAnimation(isExpanding ? Constants.islandMorph : Constants.contentSwap) {
            currentState = targetState
        }
    }

    func beginShelfDragPresentation() {
        guard shelfEnabled else { return }

        isShelfDragActive = true
        cancelAutoDismiss()
        cancelFullExpandedDismiss()
        cancelHoverActivation()

        activeModule = .shelf
        fullExpandedSelectedTab = .module(.shelf)

        let targetState: IslandState = .fullExpanded
        let isExpanding = currentState == .compact
        if isExpanding {
            setPhase(.fullExpanding, settleDelay: Constants.phaseExpandSettle, settledPhase: .fullInteractive)
        }
        withAnimation(isExpanding ? Constants.islandMorph : Constants.contentSwap) {
            currentState = targetState
        }
    }

    func endShelfDragPresentation() {
        isShelfDragActive = false

        guard !isHovering else { return }
        if currentState == .fullExpanded {
            scheduleFullExpandedDismiss()
        } else if currentState == .expanded {
            scheduleAutoDismiss()
        }
    }

    func presentNotificationsFullExpanded() {
        guard notificationsEnabled, NotificationManager.shared.latestNotification != nil else { return }

        cancelAutoDismiss()
        cancelFullExpandedDismiss()
        cancelHoverActivation()

        activeModule = .notifications
        fullExpandedSelectedTab = .module(.notifications)

        setPhase(.fullExpanding, settleDelay: Constants.phaseExpandSettle, settledPhase: .fullInteractive)
        withAnimation(Constants.islandMorph) {
            currentState = .fullExpanded
        }
    }

    func rememberShelfAsDefault() {
        guard shelfEnabled, !ShelfStore.shared.isEmpty else { return }
        shelfDefaultToShelf = true
    }

    private var shouldDefaultToShelf: Bool {
        shelfEnabled && shelfDefaultToShelf && !ShelfStore.shared.isEmpty
    }

    private func updateShelfDefaultSelection(for tab: FullExpandedTab) {
        switch tab {
        case .module(.shelf):
            shelfDefaultToShelf = !ShelfStore.shared.isEmpty
        default:
            shelfDefaultToShelf = false
        }
    }

}

import AppKit
import SwiftUI
import Combine

enum WindowDropZone: String, CaseIterable {
    case topLeft
    case topHalf
    case topRight
    case leftHalf
    case fullScreen
    case rightHalf
    case bottomLeft
    case bottomHalf
    case bottomRight
    
    func targetFrame(for visibleFrame: CGRect) -> CGRect {
        let halfWidth = floor(visibleFrame.width / 2)
        let rightWidth = visibleFrame.width - halfWidth
        let halfHeight = floor(visibleFrame.height / 2)
        let topHeight = visibleFrame.height - halfHeight

        switch self {
        case .topLeft:
            return CGRect(x: visibleFrame.minX, y: visibleFrame.maxY - topHeight, width: halfWidth, height: topHeight)
        case .topHalf:
            return CGRect(x: visibleFrame.minX, y: visibleFrame.maxY - topHeight, width: visibleFrame.width, height: topHeight)
        case .topRight:
            return CGRect(x: visibleFrame.maxX - rightWidth, y: visibleFrame.maxY - topHeight, width: rightWidth, height: topHeight)
        case .leftHalf:
            return CGRect(x: visibleFrame.minX, y: visibleFrame.minY, width: halfWidth, height: visibleFrame.height)
        case .fullScreen:
            return visibleFrame
        case .rightHalf:
            return CGRect(x: visibleFrame.maxX - rightWidth, y: visibleFrame.minY, width: rightWidth, height: visibleFrame.height)
        case .bottomLeft:
            return CGRect(x: visibleFrame.minX, y: visibleFrame.minY, width: halfWidth, height: halfHeight)
        case .bottomHalf:
            return CGRect(x: visibleFrame.minX, y: visibleFrame.minY, width: visibleFrame.width, height: halfHeight)
        case .bottomRight:
            return CGRect(x: visibleFrame.maxX - rightWidth, y: visibleFrame.minY, width: rightWidth, height: halfHeight)
        }
    }
}

enum SnapPreviewPhase {
    case appearing
    case tracking
    case confirming
    case dismissing
}

struct SnapPreviewState {
    var isVisible: Bool
    var activeZone: WindowDropZone?
    var targetFrame: CGRect
    var screenFrame: CGRect
    var activationPoint: CGPoint
    var phase: SnapPreviewPhase
}

private final class AccessibilityWindow {
    let element: AXUIElement

    init(_ element: AXUIElement) {
        self.element = element
    }

    var pid: pid_t? {
        var result = pid_t(0)
        guard AXUIElementGetPid(element, &result) == .success else { return nil }
        return result
    }

    var windowNumber: Int? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, "AXWindowNumber" as CFString, &value) == .success else {
            return nil
        }
        if let number = value as? NSNumber { return number.intValue }
        return value as? Int
    }

    var isResizable: Bool {
        var settable = DarwinBoolean(false)
        let result = AXUIElementIsAttributeSettable(element, kAXSizeAttribute as CFString, &settable)
        guard result == .success else { return true }
        return settable.boolValue
    }

    var frame: CGRect? {
        guard let position = pointValue(kAXPositionAttribute as CFString),
              let size = sizeValue(kAXSizeAttribute as CFString) else {
            return nil
        }
        return CGRect(origin: position, size: size)
    }

    func setFrame(_ frame: CGRect, adjustSizeFirst: Bool = true) {
        let appElement = applicationElement
        let enhancedUI = appElement.flatMap { Self.boolValue($0, "AXEnhancedUserInterface" as CFString) }

        if enhancedUI == true, let appElement {
            AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse)
        }

        if adjustSizeFirst {
            setWrappedValue(frame.size, attribute: kAXSizeAttribute as CFString, type: .cgSize)
        }
        setWrappedValue(frame.origin, attribute: kAXPositionAttribute as CFString, type: .cgPoint)
        setWrappedValue(frame.size, attribute: kAXSizeAttribute as CFString, type: .cgSize)

        if enhancedUI == true, let appElement {
            AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        }
    }

    static func windowUnderCursor(at cocoaPoint: CGPoint) -> AccessibilityWindow? {
        let cgPoint = NSScreen.accessibilityPoint(from: cocoaPoint)
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(
            AXUIElementCreateSystemWide(),
            Float(cgPoint.x),
            Float(cgPoint.y),
            &element
        ) == .success, let element else {
            return nil
        }

        return windowElement(from: element).map(AccessibilityWindow.init)
    }

    static func fallbackWindow(at point: CGPoint) -> AccessibilityWindow? {
        guard let candidate = windowCandidate(at: point) else {
            guard let app = NSWorkspace.shared.frontmostApplication,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
                return nil
            }
            return focusedOrFirstWindow(for: app.processIdentifier)
        }

        let appElement = AXUIElementCreateApplication(candidate.pid)
        var windowList: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowList) == .success,
           let windows = windowList as? [AXUIElement] {
            if let exact = windows.first(where: { AccessibilityWindow($0).windowNumber == candidate.windowNumber }) {
                return AccessibilityWindow(exact)
            }
            if let first = windows.first {
                return AccessibilityWindow(first)
            }
        }

        return focusedOrFirstWindow(for: candidate.pid)
    }

    private var applicationElement: AXUIElement? {
        guard let pid else { return nil }
        return AXUIElementCreateApplication(pid)
    }

    private func pointValue(_ attribute: CFString) -> CGPoint? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success,
              let value,
              CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        var output = CGPoint.zero
        let axValue = unsafeBitCast(value, to: AXValue.self)
        return AXValueGetValue(axValue, .cgPoint, &output) ? output : nil
    }

    private func sizeValue(_ attribute: CFString) -> CGSize? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success,
              let value,
              CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        var output = CGSize.zero
        let axValue = unsafeBitCast(value, to: AXValue.self)
        return AXValueGetValue(axValue, .cgSize, &output) ? output : nil
    }

    private func setWrappedValue<T>(_ value: T, attribute: CFString, type: AXValueType) {
        var mutableValue = value
        guard let axValue = AXValueCreate(type, &mutableValue) else { return }
        let result = AXUIElementSetAttributeValue(element, attribute, axValue)
        if result != .success {
            print("[WindowSnapEngine] Failed setting \(attribute): \(result.rawValue)")
        }
    }

    private static func boolValue(_ element: AXUIElement, _ attribute: CFString) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value as? Bool
    }

    private static func role(of element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    private static func windowElement(from element: AXUIElement) -> AXUIElement? {
        if role(of: element) == kAXWindowRole as String {
            return element
        }

        var windowRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXWindowAttribute as CFString, &windowRef) == .success,
           let window = windowRef {
            return (window as! AXUIElement)
        }

        return nil
    }

    private static func focusedOrFirstWindow(for pid: pid_t) -> AccessibilityWindow? {
        let appElement = AXUIElementCreateApplication(pid)

        var focusedRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedRef) == .success,
           let focused = focusedRef {
            return AccessibilityWindow(focused as! AXUIElement)
        }

        var windowList: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowList) == .success,
           let windows = windowList as? [AXUIElement],
           let first = windows.first {
            return AccessibilityWindow(first)
        }

        return nil
    }

    private static func windowCandidate(at point: CGPoint) -> (pid: pid_t, windowNumber: Int?)? {
        guard let windowInfo = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return nil
        }

        let ourPID = ProcessInfo.processInfo.processIdentifier
        let cgPoint = NSScreen.accessibilityPoint(from: point)

        for window in windowInfo {
            guard let rawPID = window[kCGWindowOwnerPID as String] as? Int,
                  let pid = pid_t(exactly: rawPID),
                  pid != ourPID,
                  let layer = window[kCGWindowLayer as String] as? Int,
                  layer == 0,
                  let boundsDict = window[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.contains(cgPoint) else {
                continue
            }

            return (pid, window[kCGWindowNumber as String] as? Int)
        }

        return nil
    }
}

private enum WindowSnapEngine {
    static func snap(_ window: AccessibilityWindow, to zone: WindowDropZone, on screen: NSScreen) {
        let targetFrame = zone.targetFrame(for: screen.visibleFrame)
        let targetAXFrame = NSScreen.accessibilityFrame(from: targetFrame, on: screen)

        if window.isResizable {
            window.setFrame(targetAXFrame)
            bestEffortFit(window, targetAXFrame: targetAXFrame, visibleFrame: screen.visibleFrame, screen: screen)
        } else {
            alignFixedSize(window, in: targetFrame, zone: zone, screen: screen)
        }

        if let result = window.frame {
            print("[WindowSnapEngine] Zone: \(zone.rawValue), target: \(targetAXFrame), result: \(result)")
        }
    }

    private static func alignFixedSize(
        _ window: AccessibilityWindow,
        in targetFrame: CGRect,
        zone: WindowDropZone,
        screen: NSScreen
    ) {
        guard let currentAXFrame = window.frame else { return }
        let currentFrame = NSScreen.cocoaFrame(from: currentAXFrame, on: screen)
        let width = min(currentFrame.width, targetFrame.width)
        let height = min(currentFrame.height, targetFrame.height)
        let x: CGFloat
        let y: CGFloat

        switch zone {
        case .topLeft, .leftHalf, .bottomLeft:
            x = targetFrame.minX
        case .topRight, .rightHalf, .bottomRight:
            x = targetFrame.maxX - width
        case .topHalf, .fullScreen, .bottomHalf:
            x = targetFrame.midX - width / 2
        }

        switch zone {
        case .topLeft, .topHalf, .topRight:
            y = targetFrame.maxY - height
        case .bottomLeft, .bottomHalf, .bottomRight:
            y = targetFrame.minY
        case .leftHalf, .fullScreen, .rightHalf:
            y = targetFrame.midY - height / 2
        }

        let fallback = clamp(
            CGRect(x: x, y: y, width: width, height: height),
            to: screen.visibleFrame
        )
        window.setFrame(NSScreen.accessibilityFrame(from: fallback, on: screen), adjustSizeFirst: false)
    }

    private static func bestEffortFit(
        _ window: AccessibilityWindow,
        targetAXFrame: CGRect,
        visibleFrame: CGRect,
        screen: NSScreen
    ) {
        guard let appliedAXFrame = window.frame else { return }
        var appliedFrame = NSScreen.cocoaFrame(from: appliedAXFrame, on: screen)

        if abs(appliedFrame.width - NSScreen.cocoaFrame(from: targetAXFrame, on: screen).width) > 8 ||
            abs(appliedFrame.height - NSScreen.cocoaFrame(from: targetAXFrame, on: screen).height) > 8 {
            appliedFrame = clamp(appliedFrame, to: visibleFrame)
            window.setFrame(NSScreen.accessibilityFrame(from: appliedFrame, on: screen), adjustSizeFirst: false)
            return
        }

        let fitted = clamp(appliedFrame, to: visibleFrame)
        if fitted != appliedFrame {
            window.setFrame(NSScreen.accessibilityFrame(from: fitted, on: screen), adjustSizeFirst: false)
        }
    }

    private static func clamp(_ frame: CGRect, to bounds: CGRect) -> CGRect {
        var result = frame

        if result.width >= bounds.width {
            result.origin.x = bounds.minX
        } else {
            result.origin.x = min(max(result.minX, bounds.minX), bounds.maxX - result.width)
        }

        if result.height >= bounds.height {
            result.origin.y = bounds.minY
        } else {
            result.origin.y = min(max(result.minY, bounds.minY), bounds.maxY - result.height)
        }

        return result
    }
}

@MainActor
private final class SnapPreviewController {
    private var panel: NSPanel?
    private var previewView: SnapPreviewOverlayView?
    private var currentScreen: NSScreen?
    private var hideWorkItem: DispatchWorkItem?

    func show(activationPoint: CGPoint, zone: WindowDropZone, on screen: NSScreen) {
        hideWorkItem?.cancel()
        hideWorkItem = nil

        ensurePanel(on: screen)
        guard let panel, let previewView else { return }

        let targetFrame = zone.targetFrame(for: screen.visibleFrame)
        let state = SnapPreviewState(
            isVisible: true,
            activeZone: zone,
            targetFrame: targetFrame,
            screenFrame: screen.frame,
            activationPoint: activationPoint,
            phase: .appearing
        )

        previewView.begin(state: state)
        panel.orderFrontRegardless()
    }

    func update(zone: WindowDropZone, on screen: NSScreen, activationPoint: CGPoint) {
        ensurePanel(on: screen)
        guard let panel, let previewView else { return }

        let targetFrame = zone.targetFrame(for: screen.visibleFrame)
        let state = SnapPreviewState(
            isVisible: true,
            activeZone: zone,
            targetFrame: targetFrame,
            screenFrame: screen.frame,
            activationPoint: activationPoint,
            phase: .tracking
        )

        previewView.update(state: state)
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    func confirmAndDismiss() {
        hideWorkItem?.cancel()
        previewView?.confirm()

        let workItem = DispatchWorkItem { [weak self] in
            self?.dismiss()
        }
        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: workItem)
    }

    func cancel() {
        hideWorkItem?.cancel()
        previewView?.dismiss()

        let workItem = DispatchWorkItem { [weak self] in
            self?.dismiss()
        }
        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14, execute: workItem)
    }

    private func dismiss() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
        panel?.orderOut(nil)
        previewView?.reset()
    }

    private func ensurePanel(on screen: NSScreen) {
        if currentScreen === screen, let panel {
            if panel.frame != screen.frame {
                panel.setFrame(screen.frame, display: true)
            }
            return
        }

        panel?.orderOut(nil)

        let panel = NSPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.animationBehavior = .none
        panel.becomesKeyOnlyIfNeeded = false
        panel.isReleasedWhenClosed = false

        let previewView = SnapPreviewOverlayView(frame: CGRect(origin: .zero, size: screen.frame.size))
        previewView.autoresizingMask = [.width, .height]
        panel.contentView = previewView

        currentScreen = screen
        self.panel = panel
        self.previewView = previewView
    }
}

private final class SnapPreviewOverlayView: NSView {
    private let glowLayer = CAShapeLayer()
    private let fillLayer = CAShapeLayer()
    private let strokeLayer = CAShapeLayer()
    private var lastState: SnapPreviewState?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupLayers()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupLayers()
    }

    override var isFlipped: Bool { false }

    func begin(state: SnapPreviewState) {
        lastState = state
        let startRect = capsuleFrame(around: localPoint(from: state.activationPoint, screenFrame: state.screenFrame))
        let endRect = localRect(from: state.targetFrame, screenFrame: state.screenFrame)
        set(rect: startRect, opacity: 0.0, animated: false)
        set(rect: endRect, opacity: 1.0, animated: true, duration: 0.22, timing: .spring)
    }

    func update(state: SnapPreviewState) {
        let previousState = lastState
        lastState = state

        guard state.activeZone != previousState?.activeZone ||
              state.targetFrame != previousState?.targetFrame ||
              state.screenFrame != previousState?.screenFrame else { return }
        let rect = localRect(from: state.targetFrame, screenFrame: state.screenFrame)
        set(rect: rect, opacity: 1.0, animated: true, duration: 0.16, timing: .spring)
    }

    func confirm() {
        guard let state = lastState else { return }
        lastState = SnapPreviewState(
            isVisible: state.isVisible,
            activeZone: state.activeZone,
            targetFrame: state.targetFrame,
            screenFrame: state.screenFrame,
            activationPoint: state.activationPoint,
            phase: .confirming
        )
        animatePulse()
    }

    func dismiss() {
        guard let presentation = fillLayer.presentation() else {
            set(rect: .zero, opacity: 0.0, animated: false)
            return
        }
        let rect = presentation.frame
        set(rect: rect, opacity: 0.0, animated: true, duration: 0.12, timing: .easeOut)
    }

    func reset() {
        lastState = nil
        set(rect: .zero, opacity: 0.0, animated: false)
    }

    private func setupLayers() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        glowLayer.fillColor = NSColor.systemBlue.withAlphaComponent(0.12).cgColor
        glowLayer.shadowColor = NSColor.systemBlue.cgColor
        glowLayer.shadowOpacity = 0.34
        glowLayer.shadowRadius = 26
        glowLayer.shadowOffset = .zero

        fillLayer.fillColor = NSColor.systemBlue.withAlphaComponent(0.16).cgColor

        strokeLayer.fillColor = NSColor.clear.cgColor
        strokeLayer.strokeColor = NSColor.systemBlue.withAlphaComponent(0.72).cgColor
        strokeLayer.lineWidth = 3

        [glowLayer, fillLayer, strokeLayer].forEach {
            $0.opacity = 0
            layer?.addSublayer($0)
        }
    }

    private func set(
        rect: CGRect,
        opacity: Float,
        animated: Bool,
        duration: CFTimeInterval = 0.18,
        timing: AnimationTiming = .easeOut
    ) {
        let previewRect = rect.insetBy(dx: 12, dy: 12)
        let glowRect = previewRect.insetBy(dx: -8, dy: -8)
        CATransaction.begin()
        CATransaction.setDisableActions(true)

        apply(to: glowLayer, rect: glowRect, opacity: opacity, animated: animated, duration: duration, timing: timing)
        apply(to: fillLayer, rect: previewRect, opacity: opacity, animated: animated, duration: duration, timing: timing)
        apply(to: strokeLayer, rect: previewRect, opacity: opacity, animated: animated, duration: duration, timing: timing)

        CATransaction.commit()
    }

    private func apply(
        to layer: CAShapeLayer,
        rect: CGRect,
        opacity: Float,
        animated: Bool,
        duration: CFTimeInterval,
        timing: AnimationTiming
    ) {
        let path = CGPath(roundedRect: rect, cornerWidth: 18, cornerHeight: 18, transform: nil)

        if animated {
            let pathAnimation = CABasicAnimation(keyPath: "path")
            pathAnimation.fromValue = layer.presentation()?.path ?? layer.path
            pathAnimation.toValue = path
            pathAnimation.duration = duration
            pathAnimation.timingFunction = timing.timingFunction

            let opacityAnimation = CABasicAnimation(keyPath: "opacity")
            opacityAnimation.fromValue = layer.presentation()?.opacity ?? layer.opacity
            opacityAnimation.toValue = opacity
            opacityAnimation.duration = min(duration, 0.14)
            opacityAnimation.timingFunction = CAMediaTimingFunction(name: .easeOut)

            layer.add(pathAnimation, forKey: "snapPreview.path")
            layer.add(opacityAnimation, forKey: "snapPreview.opacity")
        }

        layer.path = path
        layer.opacity = opacity
    }

    private func animatePulse() {
        guard let path = fillLayer.presentation()?.path ?? fillLayer.path else { return }

        let pulse = CABasicAnimation(keyPath: "lineWidth")
        pulse.fromValue = 3
        pulse.toValue = 7
        pulse.duration = 0.08
        pulse.autoreverses = true
        pulse.timingFunction = CAMediaTimingFunction(name: .easeOut)
        strokeLayer.add(pulse, forKey: "snapPreview.confirmLineWidth")

        let flash = CABasicAnimation(keyPath: "opacity")
        flash.fromValue = fillLayer.presentation()?.opacity ?? fillLayer.opacity
        flash.toValue = 0.28
        flash.duration = 0.08
        flash.autoreverses = true
        flash.timingFunction = CAMediaTimingFunction(name: .easeOut)
        fillLayer.add(flash, forKey: "snapPreview.confirmOpacity")

        let pathPulse = CABasicAnimation(keyPath: "path")
        pathPulse.fromValue = path
        pathPulse.toValue = path
        pathPulse.duration = 0.16
        glowLayer.add(pathPulse, forKey: "snapPreview.confirmPath")
    }

    private func localRect(from screenRect: CGRect, screenFrame: CGRect) -> CGRect {
        CGRect(
            x: screenRect.minX - screenFrame.minX,
            y: screenRect.minY - screenFrame.minY,
            width: screenRect.width,
            height: screenRect.height
        )
    }

    private func localPoint(from screenPoint: CGPoint, screenFrame: CGRect) -> CGPoint {
        CGPoint(x: screenPoint.x - screenFrame.minX, y: screenPoint.y - screenFrame.minY)
    }

    private func capsuleFrame(around point: CGPoint) -> CGRect {
        CGRect(x: point.x - 34, y: point.y - 12, width: 68, height: 24)
    }

    private enum AnimationTiming {
        case easeOut
        case spring

        var timingFunction: CAMediaTimingFunction {
            switch self {
            case .easeOut:
                return CAMediaTimingFunction(name: .easeOut)
            case .spring:
                return CAMediaTimingFunction(controlPoints: 0.18, 0.92, 0.2, 1.0)
            }
        }
    }
}

@MainActor
class WindowDragManager: ObservableObject {
    static let shared = WindowDragManager()
    
    @Published var activeZone: WindowDropZone? = nil
    @Published var isDraggingWindow: Bool = false
    
    private var pollTimer: Timer?
    private var wasDraggedToTop: Bool = false
    private var wasLeftButtonDown: Bool = false
    private var dragSession: WindowDragSession?
    private var resetWorkItem: DispatchWorkItem?
    private var snapActivationPoint: CGPoint?
    private var isSnapPreviewVisible = false
    private var moduleBeforeSnapPresentation: ModuleType?
    private let snapPreviewController = SnapPreviewController()

    private struct WindowDragSession {
        let window: AccessibilityWindow
        let screen: NSScreen

        func withScreen(_ screen: NSScreen) -> WindowDragSession {
            WindowDragSession(window: window, screen: screen)
        }
    }
    
    private init() {}
    
    func startMonitoring() {
        guard pollTimer == nil else { return }
        print("[WindowDragManager] ✅ Starting mouse polling timer")
        
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.pollMouseState()
            }
        }
    }
    
    func stopMonitoring() {
        pollTimer?.invalidate()
        pollTimer = nil
        snapPreviewController.cancel()
    }

    private func pollMouseState() {
        guard AppState.shared.windowManagerEnabled else { return }
        
        let isLeftDown = NSEvent.pressedMouseButtons & 1 != 0
        let mouseLocation = NSEvent.mouseLocation
        
        if isLeftDown {
            let screen = NSScreen.screens.first { $0.frame.contains(mouseLocation) } ?? NSScreen.main
            guard let screen = screen else { return }
            
            if !wasLeftButtonDown {
                dragSession = makeDragSession(at: mouseLocation, on: screen)
                resetWorkItem?.cancel()
                resetWorkItem = nil
            }
            
            if isInDropTrigger(mouseLocation, on: screen) {
                if !wasDraggedToTop {
                    // Check accessibility (don't prompt)
                    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false] as CFDictionary
                    let isTrusted = AXIsProcessTrustedWithOptions(options)
                    guard isTrusted else { return }

                    if dragSession == nil {
                        dragSession = makeDragSession(at: mouseLocation, on: screen)
                    } else {
                        dragSession = dragSession?.withScreen(screen)
                    }
                    guard dragSession != nil else { return }

                    wasDraggedToTop = true
                    isDraggingWindow = true
                    snapActivationPoint = mouseLocation

                    if AppState.shared.currentState != .fullExpanded || AppState.shared.activeBuiltInModule != .windowManager {
                        moduleBeforeSnapPresentation = AppState.shared.activeModule == .windowManager
                            ? nil
                            : AppState.shared.activeModule
                        AppState.shared.showHUD(module: .windowManager, autoDismiss: false)
                        AppState.shared.fullyExpand()
                    }
                }

                updateGesturePreview(at: mouseLocation, on: screen)
            } else if wasDraggedToTop {
                dragSession = dragSession?.withScreen(screen)
                updateGesturePreview(at: mouseLocation, on: screen)
            }
            
            wasLeftButtonDown = true
            
        } else if wasLeftButtonDown {
            // Mouse button was just released
            wasLeftButtonDown = false
            
            if wasDraggedToTop {
                wasDraggedToTop = false
                isDraggingWindow = false
                
                if let zone = activeZone {
                    let session = dragSession
                    activeZone = nil
                    snapPreviewController.confirmAndDismiss()
                    
                    // Delay dismiss so the user sees confirmation
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        AppState.shared.dismiss()
                    }
                    resetDragSession(cancelPreview: false)

                    if let session {
                        DispatchQueue.main.async {
                            WindowSnapEngine.snap(session.window, to: zone, on: session.screen)
                        }
                    }
                } else {
                    snapPreviewController.cancel()
                    scheduleReset(after: 10.0)
                }
            }
        }
    }

    private func isInDropTrigger(_ point: CGPoint, on screen: NSScreen) -> Bool {
        if let notch = ScreenDetector.notchRect(screen: screen) {
            return notch.insetBy(dx: -24, dy: -20).contains(point)
        }

        let triggerWidth: CGFloat = 220
        let triggerHeight: CGFloat = 56
        let fallbackRect = CGRect(
            x: screen.frame.midX - triggerWidth / 2,
            y: screen.frame.maxY - triggerHeight,
            width: triggerWidth,
            height: triggerHeight
        )
        return fallbackRect.contains(point)
    }

    private func updateGesturePreview(at mouseLocation: CGPoint, on screen: NSScreen) {
        let zone = gestureZone(at: mouseLocation, on: screen)
        let previousZone = activeZone
        activeZone = zone

        guard let zone else {
            snapPreviewController.cancel()
            isSnapPreviewVisible = false
            return
        }

        let activationPoint = snapActivationPoint ?? mouseLocation
        if isSnapPreviewVisible {
            snapPreviewController.update(zone: zone, on: screen, activationPoint: activationPoint)
        } else {
            snapPreviewController.show(activationPoint: activationPoint, zone: zone, on: screen)
            isSnapPreviewVisible = true
        }

        if previousZone != zone,
           AppState.shared.notchHapticIntensity != NotchHapticIntensity.off.rawValue {
            HapticFeedbackController.play(named: "selection")
        }
    }

    private func gestureZone(at mouseLocation: CGPoint, on screen: NSScreen) -> WindowDropZone? {
        let frame = screen.visibleFrame
        guard frame.width > 0, frame.height > 0 else {
            return nil
        }

        let clampedX = min(max(mouseLocation.x, frame.minX), frame.maxX - 0.01)
        let clampedY = min(max(mouseLocation.y, frame.minY), frame.maxY - 0.01)
        let column = min(2, max(0, Int(((clampedX - frame.minX) / frame.width) * 3)))
        let row = min(2, max(0, Int(((frame.maxY - clampedY) / frame.height) * 3)))
        return zone(row: row, column: column)
    }

    private func zone(row: Int, column: Int) -> WindowDropZone {
        let grid: [[WindowDropZone]] = [
            [.topLeft, .topHalf, .topRight],
            [.leftHalf, .fullScreen, .rightHalf],
            [.bottomLeft, .bottomHalf, .bottomRight]
        ]
        return grid[row][column]
    }
    
    private func makeDragSession(at point: CGPoint, on screen: NSScreen) -> WindowDragSession? {
        let window = AccessibilityWindow.windowUnderCursor(at: point)
            ?? AccessibilityWindow.fallbackWindow(at: point)
        guard let window else { return nil }
        return WindowDragSession(window: window, screen: screen)
    }

    private func scheduleReset(after delay: TimeInterval) {
        resetWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            AppState.shared.dismiss()
            self?.resetDragSession()
        }
        resetWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func resetDragSession(cancelPreview: Bool = true) {
        resetWorkItem?.cancel()
        resetWorkItem = nil
        activeZone = nil
        isDraggingWindow = false
        wasDraggedToTop = false
        dragSession = nil
        snapActivationPoint = nil
        isSnapPreviewVisible = false
        restoreModuleAfterSnapPresentation()
        if cancelPreview {
            snapPreviewController.cancel()
        }
    }

    private func restoreModuleAfterSnapPresentation() {
        let appState = AppState.shared
        if appState.fullExpandedSelectedTab == .module(.windowManager) {
            appState.fullExpandedSelectedTab = .home
        }

        if appState.activeModule == .windowManager {
            appState.activeModule = moduleBeforeSnapPresentation
        }

        moduleBeforeSnapPresentation = nil
    }
}

private extension NSScreen {
    static var screensFrame: CGRect {
        NSScreen.screens.reduce(CGRect.null) { partialResult, screen in
            partialResult.union(screen.frame)
        }
    }

    static func accessibilityPoint(from cocoaPoint: CGPoint) -> CGPoint {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(cocoaPoint) }) else {
            return CGPoint(x: cocoaPoint.x, y: screensFrame.maxY - cocoaPoint.y)
        }

        return CGPoint(
            x: cocoaPoint.x,
            y: displayBounds(for: screen).minY + (screen.frame.maxY - cocoaPoint.y)
        )
    }

    static func accessibilityFrame(from cocoaFrame: CGRect, on screen: NSScreen) -> CGRect {
        CGRect(
            x: cocoaFrame.minX,
            y: displayBounds(for: screen).minY + (screen.frame.maxY - cocoaFrame.maxY),
            width: cocoaFrame.width,
            height: cocoaFrame.height
        )
    }

    static func cocoaFrame(from accessibilityFrame: CGRect, on screen: NSScreen) -> CGRect {
        CGRect(
            x: accessibilityFrame.minX,
            y: screen.frame.maxY - (accessibilityFrame.minY - displayBounds(for: screen).minY) - accessibilityFrame.height,
            width: accessibilityFrame.width,
            height: accessibilityFrame.height
        )
    }

    private static func displayBounds(for screen: NSScreen) -> CGRect {
        guard let displayIDString = ScreenDetector.displayIDString(for: screen),
              let displayID = CGDirectDisplayID(displayIDString),
              CGDisplayIsActive(displayID) != 0 else {
            return CGRect(x: 0, y: 0, width: screen.frame.width, height: screen.frame.height)
        }
        return CGDisplayBounds(displayID)
    }
}
