import AppKit
import SwiftUI
import Carbon.HIToolbox
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var islandWindowController: IslandWindowController?
    private var onboardingWindowController: OnboardingWindowController?
    private var updateWindowController: UpdateWindowController?
    private var updateCancellable: AnyCancellable?
    private var statusItem: NSStatusItem?
    private var menuBarDefaultsObserver: NSObjectProtocol?
    private var quitHotkeyMonitor: Any?
    private var didBootstrapApp = false
    private static var fallbackSettingsWindowController: NSWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Analytics.start()
        Analytics.track("app_launched", properties: [
            "version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            "build": Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "unknown"
        ])

        registerURLHandler()
        installQuitHotkeyMonitor()

        // defaults write com.rsrk.XNotch "debug.alwaysShowOnboarding" -bool true
        let shouldShowOnboarding = !AppState.shared.onboardingCompleted || AppState.shared.debugAlwaysShowOnboarding
        if shouldShowOnboarding {
            showOnboardingIfNeeded()
        } else {
            bootstrapApp()
        }
    }

    deinit {
        if let quitHotkeyMonitor {
            NSEvent.removeMonitor(quitHotkeyMonitor)
        }
    }

    private func bootstrapApp() {
        guard !didBootstrapApp else { return }
        didBootstrapApp = true
        setupIslandWindow()
        applyMenuBarVisibility()
        observeMenuBarSetting()
        initializeManagers()
    }

    private func showOnboardingIfNeeded() {
        applyMenuBarVisibility()
        observeMenuBarSetting()

        // LSUIElement apps can't reliably bring windows to the front.
        // Temporarily become a regular app so the onboarding window appears.
        NSApp.setActivationPolicy(.regular)

        guard onboardingWindowController == nil else {
            onboardingWindowController?.show()
            return
        }

        onboardingWindowController = OnboardingWindowController { [weak self] in
            self?.completeOnboarding()
        } onOpenSettings: {
            Self.showSettingsWindow()
        }
        onboardingWindowController?.show()
    }

    private func completeOnboarding() {
        AppState.shared.onboardingCompleted = true
        onboardingWindowController?.close()
        onboardingWindowController = nil

        // Revert to agent app (no dock icon) now that onboarding is done.
        NSApp.setActivationPolicy(.accessory)
        bootstrapApp()
    }

    // MARK: - Manager Initialization

    private func initializeManagers() {
        let state = AppState.shared

        // Eagerly initialize all enabled managers so they start monitoring
        if state.nowPlayingEnabled { _ = NowPlayingManager.shared }
        if state.volumeHUDEnabled { _ = VolumeManager.shared }
        _ = BrightnessManager.shared
        if state.batteryEnabled { _ = BatteryManager.shared }
        if state.connectivityEnabled {
            _ = WiFiManager.shared
            if PermissionsManager.shared.check(.bluetooth) {
                _ = BluetoothManager.shared
            }
        }
        if state.calendarEnabled, PermissionsManager.shared.check(.calendar) {
            _ = CalendarManager.shared
        }
        if state.weatherEnabled {
            _ = WeatherManager.shared
        }
        if state.notificationsEnabled {
            Task { @MainActor in
                if await PermissionsManager.shared.notificationsGranted() {
                    _ = NotificationManager.shared
                }
            }
        }

        WindowDragManager.shared.startMonitoring()

        UpdateChecker.shared.checkIfDue()
        observeUpdateState()
    }

    private func observeUpdateState() {
        updateCancellable = UpdateChecker.shared.$checkState
            .compactMap { state -> (String, URL, URL?)? in
                if case .updateAvailable(let version, let releaseURL, let downloadURL) = state {
                    return (version, releaseURL, downloadURL)
                }
                return nil
            }
            .first()
            .receive(on: RunLoop.main)
            .sink { [weak self] version, releaseURL, downloadURL in
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    self?.showUpdateDialog(version: version, releaseURL: releaseURL, downloadURL: downloadURL)
                }
            }
    }

    private func showUpdateDialog(version: String, releaseURL: URL, downloadURL: URL?) {
        let controller = UpdateWindowController(version: version, releaseURL: releaseURL, downloadURL: downloadURL)
        updateWindowController = controller
        controller.show()
    }

    private func registerURLHandler() {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleIncomingURL(event:replyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    private func installQuitHotkeyMonitor() {
        guard quitHotkeyMonitor == nil else { return }

        quitHotkeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            QuitHotkeyGuard.shouldBlock(event) ? nil : event
        }
    }

    @objc
    private func handleIncomingURL(event: NSAppleEventDescriptor, replyEvent: NSAppleEventDescriptor?) {
        guard let urlString = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
              let url = URL(string: urlString) else {
            return
        }

    }

    // MARK: - Island Window

    private func setupIslandWindow() {
        islandWindowController = IslandWindowController()
        islandWindowController?.showIsland()
    }

    // MARK: - Menu Bar

    private func applyMenuBarVisibility() {
        if AppState.shared.showMenuBarIcon {
            installStatusItem()
        } else {
            removeStatusItem()
        }
    }

    private func installStatusItem() {
        guard statusItem == nil else { return }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = item.button {
            button.image = NSImage(systemSymbolName: Constants.menuBarIconName, accessibilityDescription: "XNotch")
        }

        let menu = NSMenu()
        menu.addItem(makeMenuItem(title: "Now Playing", action: #selector(showNowPlaying)))
        menu.addItem(makeMenuItem(title: "Battery", action: #selector(showBattery)))
        menu.addItem(NSMenuItem.separator())

        let modulesItem = NSMenuItem(title: "Modules", action: nil, keyEquivalent: "")
        let modulesMenu = NSMenu()
        for module in ModuleType.allCases {
            let moduleItem = NSMenuItem(title: module.displayName, action: #selector(toggleModule(_:)), keyEquivalent: "")
            moduleItem.target = self
            moduleItem.representedObject = module.rawValue
            moduleItem.state = AppState.shared.isModuleEnabled(module) ? .on : .off
            modulesMenu.addItem(moduleItem)
        }
        modulesItem.submenu = modulesMenu
        menu.addItem(modulesItem)

        menu.addItem(NSMenuItem.separator())
        menu.addItem(makeMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(makeMenuItem(title: "Quit XNotch", action: #selector(quitApp), keyEquivalent: "q"))

        item.menu = menu
        statusItem = item
    }

    private func removeStatusItem() {
        guard let item = statusItem else { return }
        NSStatusBar.system.removeStatusItem(item)
        statusItem = nil
    }

    private func observeMenuBarSetting() {
        guard menuBarDefaultsObserver == nil else { return }
        menuBarDefaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.applyMenuBarVisibility()
            }
        }
    }

    private func makeMenuItem(title: String, action: Selector, keyEquivalent: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    // MARK: - Menu Actions

    @objc private func showNowPlaying() {
        AppState.shared.showHUD(module: .nowPlaying, autoDismiss: false)
    }

    @objc private func showBattery() {
        AppState.shared.showHUD(module: .battery, autoDismiss: false)
    }

    @objc private func toggleModule(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let module = ModuleType(rawValue: rawValue) else { return }

        let newState = !AppState.shared.isModuleEnabled(module)
        switch module {
        case .nowPlaying: AppState.shared.nowPlayingEnabled = newState
        case .volumeHUD: AppState.shared.volumeHUDEnabled = newState
        case .battery: AppState.shared.batteryEnabled = newState
        case .shelf: AppState.shared.shelfEnabled = newState
        case .connectivity: AppState.shared.connectivityEnabled = newState
        case .calendar: AppState.shared.calendarEnabled = newState
        case .weather: AppState.shared.weatherEnabled = newState
        case .notifications: AppState.shared.notificationsEnabled = newState
        case .teleprompter: AppState.shared.teleprompterEnabled = newState
        case .windowManager: AppState.shared.windowManagerEnabled = newState
        }
        sender.state = newState ? .on : .off
    }

    @objc private func openSettings() {
        // NSStatusItem menu actions run while the menu is still tracking.
        // Defer window presentation to the next runloop tick so it reliably appears.
        DispatchQueue.main.async {
            Self.showSettingsWindow()
        }
    }

    static func showSettingsWindow() {
        // Avoid opening the SwiftUI Settings scene via AppKit selectors in menu-bar mode.
        // macOS may reject those calls with a "use SettingsLink" warning.
        showFallbackSettingsWindow()
    }

    private static func showFallbackSettingsWindow() {
        if let window = fallbackSettingsWindowController?.window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let rootView = SettingsView()
            .environmentObject(AppState.shared)
        let hostingController = NSHostingController(rootView: rootView)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.contentView = NSHostingView(rootView: rootView)
        window.title = "XNotch Settings"
        window.titlebarAppearsTransparent = false
        window.titleVisibility = .visible
        window.toolbarStyle = .unified
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        fallbackSettingsWindowController = NSWindowController(window: window)
        fallbackSettingsWindowController?.showWindow(nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
