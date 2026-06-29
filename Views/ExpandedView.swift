import SwiftUI

struct ExpandedView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            if let module = appState.activeModule {
                switch module {
                case .nowPlaying:
                    NowPlayingExpandedView()
                case .volumeHUD:
                    SystemHUDExpandedView()
                case .battery:
                    BatteryExpandedView()
                case .shelf:
                    ShelfExpandedView()
                case .connectivity:
                    ConnectivityExpandedView()
                case .calendar:
                    CalendarExpandedView()
                case .weather:
                    WeatherExpandedView()
                case .notifications:
                    NotificationExpandedView()
                case .teleprompter:
                    TeleprompterExpandedView()
                case .windowManager:
                    WindowManagerExpandedView()
                }
            } else {
                // Default expanded view - show quick summary
                HStack(spacing: 16) {
                    ModuleSummaryItem(icon: "battery.100", label: "Battery")
                    ModuleSummaryItem(icon: "music.note", label: "Music")
                    ModuleSummaryItem(icon: "calendar", label: "Calendar")
                    ModuleSummaryItem(icon: "tray.full.fill", label: "Shelf")
                }
                .foregroundColor(.white)
            }
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var horizontalPadding: CGFloat {
        appState.activeBuiltInModule == .nowPlaying ? 4 : 8
    }
}

struct ModuleSummaryItem: View {
    let icon: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 18))
            Text(label)
                .font(.system(size: 9, weight: .medium))
        }
        .foregroundColor(.white.opacity(0.7))
    }
}

struct WindowManagerExpandedView: View {
    @ObservedObject private var manager = WindowDragManager.shared

    var body: some View {
        SnapModeGestureHintView(activeZone: manager.activeZone)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct SnapModeGestureHintView: View {
    let activeZone: WindowDropZone?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.11), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 10, y: 5)

            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.24), lineWidth: 1.4)
                    .frame(width: 54, height: 34)
                    .overlay(alignment: regionAlignment) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Color.accentColor.opacity(0.82))
                            .frame(width: regionSize.width, height: regionSize.height)
                            .padding(4)
                    }

                Image(systemName: "cursorarrow.motionlines")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.62))
                    .offset(y: 28)
            }
        }
        .frame(width: 124, height: 86)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .transition(.scale(scale: 0.96).combined(with: .opacity))
        .animation(Constants.contentSwap, value: activeZone)
    }

    private var zone: WindowDropZone {
        activeZone ?? .fullScreen
    }

    private var regionAlignment: Alignment {
        switch zone {
        case .topLeft: return .topLeading
        case .topHalf: return .top
        case .topRight: return .topTrailing
        case .leftHalf: return .leading
        case .fullScreen: return .center
        case .rightHalf: return .trailing
        case .bottomLeft: return .bottomLeading
        case .bottomHalf: return .bottom
        case .bottomRight: return .bottomTrailing
        }
    }

    private var regionSize: CGSize {
        switch zone {
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            return CGSize(width: 22, height: 13)
        case .leftHalf, .rightHalf:
            return CGSize(width: 22, height: 26)
        case .topHalf, .bottomHalf:
            return CGSize(width: 46, height: 13)
        case .fullScreen:
            return CGSize(width: 46, height: 26)
        }
    }
}
