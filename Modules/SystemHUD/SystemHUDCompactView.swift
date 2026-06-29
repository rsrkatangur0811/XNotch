import SwiftUI

struct SystemHUDCompactView: View {
    @EnvironmentObject var appState: AppState
    @ObservedObject private var volumeManager = VolumeManager.shared
    @ObservedObject private var brightnessManager = BrightnessManager.shared
    @State private var showDetails = false
    @State private var revealWorkItem: DispatchWorkItem?

    var body: some View {
        GeometryReader { proxy in
            let deadZoneWidth = notchDeadZoneWidth(for: proxy.size.width)
            let earWidth = max(0, (proxy.size.width - deadZoneWidth) / 2)

            HStack(spacing: 0) {
                HStack(spacing: 7) {
                    if showDetails {
                        HStack(spacing: 7) {
                            Image(systemName: iconName)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 18, height: 18)
                                .contentTransition(.symbolEffect(.replace))

                            Text(hudTitle)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.76))
                                .lineLimit(1)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    }
                }
                .frame(width: earWidth, alignment: .center)

                Rectangle()
                    .fill(.clear)
                    .frame(width: deadZoneWidth)

                HStack {
                    if showDetails {
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(.white.opacity(0.18))

                                Capsule()
                                    .fill(.white)
                                    .frame(width: max(0, geometry.size.width * CGFloat(clampedCurrentValue)))
                                    .animation(Constants.progressBar, value: clampedCurrentValue)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: 5)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    }
                }
                .padding(.leading, 10)
                .padding(.trailing, 24)
                .frame(width: earWidth, alignment: .leading)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .onAppear(perform: revealDetails)
        .onDisappear(perform: cancelReveal)
        .onChange(of: appState.compactHUDIsDismissing) { _, isDismissing in
            guard isDismissing else { return }
            cancelReveal()
            withAnimation(Constants.contentDismiss) {
                showDetails = false
            }
        }
        .onChange(of: appState.compactHUDType) { _, newType in
            cancelReveal()
            showDetails = false
            guard newType != nil else { return }
            revealDetails()
        }
    }

    private var iconName: String {
        switch hudType {
        case .volume:
            return volumeManager.volumeIconName
        case .brightness:
            return brightnessManager.brightnessIconName
        }
    }

    private var currentValue: Float {
        switch hudType {
        case .volume:
            return volumeManager.isMuted ? 0 : volumeManager.volume
        case .brightness:
            return brightnessManager.brightness
        }
    }

    private var clampedCurrentValue: Float {
        min(max(currentValue, 0), 1)
    }

    private var hudTitle: String {
        switch hudType {
        case .volume:
            return "Volume"
        case .brightness:
            return "Brightness"
        }
    }

    private var hudType: CompactHUDType {
        appState.compactHUDType ?? .volume
    }

    private func notchDeadZoneWidth(for availableWidth: CGFloat) -> CGFloat {
        min(max(appState.compactMinimalCenterGapWidth, 185), availableWidth * 0.46)
    }

    private func revealDetails() {
        cancelReveal()
        let workItem = DispatchWorkItem {
            withAnimation(Constants.contentReveal) {
                showDetails = true
            }
        }
        revealWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: workItem)
    }

    private func cancelReveal() {
        revealWorkItem?.cancel()
        revealWorkItem = nil
    }
}
