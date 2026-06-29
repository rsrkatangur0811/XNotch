import SwiftUI
import AppKit

struct CompactView: View {
    @EnvironmentObject var appState: AppState
    @ObservedObject private var nowPlaying = NowPlayingManager.shared
    @ObservedObject private var battery = BatteryManager.shared
    var namespace: Namespace.ID?

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if appState.shouldUseMinimalCompactLayout,
                   let module = appState.compactPresentationModule {
                    minimalCompactContent(for: module)
                } else {
                    standardCompactContent
                }
            }
            .opacity(appState.compactHUDType != nil ? 0.0 : 1.0)
            .animation(.easeOut(duration: 0.2), value: appState.compactHUDType)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .overlay {
                CompactHUDOverlay()
                    .environmentObject(appState)
            }

            if appState.showTrackChangeAlert {
                TrackChangeAlertBanner(
                    title: nowPlaying.title,
                    artist: nowPlaying.artist
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var horizontalPadding: CGFloat {
        let isNowPlayingActive = appState.activeBuiltInModule == .nowPlaying || (appState.nowPlayingEnabled && appState.activeModule == nil && !nowPlaying.title.isEmpty)
        let base: CGFloat = isNowPlayingActive ? 4 : 12
        // On non-notch Macs, add padding to keep content within the arch walls.
        if appState.usesWideCompactLayout {
            return base + appState.cornerRadius
        }
        return base
    }

    /// Resolves which module to actually display, applying priority rules:
    /// 1. Volume HUD wins in expanded state (the HUD is actively showing).
    ///    In compact state it yields to Now Playing so music reclaims the pill after dismiss.
    /// 2. Music (isPlaying) beats passive modules — battery and shelf.
    /// 3. Everything else shows as requested.
    /// Music overrides only apply when Now Playing is enabled in settings.
    private var resolvedModule: ModuleType? {
        guard let module = appState.activeModule else { return nil }
        if module == .volumeHUD {
            // In compact state the HUD has already dismissed — let music take over.
            if appState.nowPlayingEnabled, nowPlaying.isPlaying, appState.currentState == .compact {
                return .nowPlaying
            }
            return module
        }
        if appState.nowPlayingEnabled, nowPlaying.isPlaying,
           (module == .battery || module == .shelf) {
            return .nowPlaying
        }
        return module
    }

    private var standardCompactContent: some View {
        HStack(spacing: 8) {
            if let module = resolvedModule {
                switch module {
                case .nowPlaying:
                    if !appState.hideSideSlots {
                        NowPlayingCompactView(namespace: namespace)
                    }
                case .volumeHUD:
                    SystemHUDCompactView()
                case .battery:
                    BatteryCompactView()
                case .shelf:
                    ShelfCompactView()
                case .connectivity:
                    ConnectivityCompactView()
                case .calendar:
                    CalendarCompactView()
                case .weather:
                    WeatherCompactView()
                case .notifications:
                    NotificationCompactView()
                case .teleprompter:
                    TeleprompterCompactView()
                case .windowManager:
                    EmptyView()
                }
            } else if appState.nowPlayingEnabled && !nowPlaying.title.isEmpty && !appState.hideSideSlots {
                NowPlayingCompactView(namespace: namespace)
            } else if !appState.hideSideSlots {
                BatteryCompactView()
            }
        }
        .padding(.horizontal, horizontalPadding)
    }

    @ViewBuilder
    private func minimalCompactContent(for module: ModuleType) -> some View {
        switch module {
        case .nowPlaying:
            MinimalCompactLayout(
                centerGapWidth: appState.compactMinimalCenterGapWidth,
                leading: AnyView(NowPlayingMinimalCompactAlbumView(namespace: namespace)),
                trailing: AnyView(NowPlayingMinimalCompactWaveformView())
            )
        default:
            standardCompactContent
        }
    }
}

/// Two-slot layout for non-notch wide compact: leading flush-left, trailing flush-right.
private struct WideCompactLayout: View {
    @EnvironmentObject var appState: AppState
    let leading: AnyView
    let trailing: AnyView

    var body: some View {
        HStack(spacing: 0) {
            leading
                .fixedSize()
                .padding(.leading, appState.cornerRadius + 6)

            Spacer(minLength: 8)

            trailing
                .fixedSize()
                .padding(.trailing, appState.cornerRadius + 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

private struct MinimalCompactLayout: View {
    let centerGapWidth: CGFloat
    let leading: AnyView
    let trailing: AnyView

    var body: some View {
        GeometryReader { proxy in
            let gapWidth = min(centerGapWidth, proxy.size.width)
            let earWidth = max(0, (proxy.size.width - gapWidth) / 2)
            let edgeInset = min(Constants.compactMinimalOuterContentInset, max(0, earWidth - 26))

            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    Spacer(minLength: edgeInset)
                    leading
                        .frame(width: 26, alignment: .center)
                    Spacer(minLength: 0)
                }
                .frame(width: earWidth, alignment: .center)

                Color.clear
                    .frame(width: gapWidth)

                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    trailing
                        .frame(width: 26, alignment: .center)
                    Spacer(minLength: edgeInset)
                }
                .frame(width: earWidth, alignment: .center)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

private struct NowPlayingMinimalCompactAlbumView: View {
    @ObservedObject private var manager = NowPlayingManager.shared
    var namespace: Namespace.ID?

    var body: some View {
        AlbumArtView(
            image: manager.albumArt,
            size: Constants.compactMinimalAlbumArtSize,
            cornerRadius: 7,
            showBadge: false
        )
    }
}

private struct NowPlayingMinimalCompactPlaybackView: View {
    var body: some View {
        NowPlayingPlaybackCompactButton()
    }
}

private struct NowPlayingMinimalCompactWaveformView: View {
    var body: some View {
        NowPlayingPlaybackCompactButton()
    }
}

