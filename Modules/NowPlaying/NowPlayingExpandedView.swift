import SwiftUI

struct NowPlayingExpandedView: View {
    @ObservedObject private var manager = NowPlayingManager.shared
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            if appState.currentState == .fullExpanded {
                fullView
            } else {
                compactExpandedView
            }
        }
    }

    // MARK: - Compact Expanded (360x80)

    private var compactExpandedView: some View {
        HStack(spacing: 12) {
            // Album art
            AlbumArtView(image: manager.albumArt, size: 56)

            VStack(alignment: .leading, spacing: 4) {
                MarqueeText(
                    text: manager.title,
                    font: .custom("Sixta-Bold", size: 13),
                    color: .white,
                    speed: 22
                )
                .frame(height: 17)
                    .id(manager.title)
                    .transition(.push(from: .bottom))

                Text(manager.artist)
                    .font(.custom("Sixta-Medium", size: 11))
                    .foregroundColor(.white.opacity(0.7))
                    .lineLimit(1)
                    .id(manager.title + "artist")
                    .transition(.push(from: .bottom))

                // Progress bar
                ProgressBar(
                    progress: manager.progress,
                    trackHeight: 3,
                    knobSize: 8
                ) { newProgress in
                    manager.seek(to: manager.duration * newProgress)
                }
            }
            .animation(Constants.contentSwap, value: manager.title)

            // Play/Pause button
            Button(action: { manager.togglePlayPause() }) {
                Image(systemName: manager.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.white)
                    .contentTransition(.symbolEffect(.replace))
                    .animation(.spring(response: 0.35, dampingFraction: 0.7), value: manager.isPlaying)
            }
            .buttonStyle(.adaptiveGlass)
        }
    }

    // MARK: - Full Expanded (400x200+)

    private var fullView: some View {
        VStack(spacing: 8) {
            HStack(spacing: 16) {
                AlbumArtView(image: manager.albumArt, size: 90)

                VStack(alignment: .leading, spacing: 4) {
                    MarqueeText(
                        text: manager.title,
                        font: .custom("Sixta-Bold", size: 15),
                        color: .white,
                        speed: 24
                    )
                    .frame(height: 22)
                        .id(manager.title)
                        .transition(.push(from: .bottom))

                    Text(manager.artist)
                        .font(.custom("Sixta-Medium", size: 13))
                        .foregroundColor(.white.opacity(0.7))
                        .lineLimit(1)
                        .id(manager.title + "artist")
                        .transition(.push(from: .bottom))

                    Text(manager.album)
                        .font(.custom("Sixta-Light", size: 11))
                        .foregroundColor(.white.opacity(0.5))
                        .lineLimit(1)
                }
                .animation(Constants.contentSwap, value: manager.title)

                Spacer()
            }

            // Progress bar with times
            VStack(spacing: 4) {
                ProgressBar(
                    progress: manager.progress,
                    trackHeight: 4,
                    knobSize: 12
                ) { newProgress in
                    manager.seek(to: manager.duration * newProgress)
                }

                HStack {
                    Text(manager.formattedElapsedTime)
                        .font(.custom("Sixta-Regular", size: 10))
                        .foregroundColor(.white.opacity(0.5))
                    Spacer()
                    Text(manager.formattedDuration)
                        .font(.custom("Sixta-Regular", size: 10))
                        .foregroundColor(.white.opacity(0.5))
                }
            }

            // Playback controls
            AdaptiveGlassContainer {
                HStack(spacing: 16) {
                    AppleMusicSkipButton(isForward: false) {
                        manager.previousTrack()
                    }

                    Button(action: {
                        manager.togglePlayPause()
                    }) {
                        Image(systemName: manager.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.white)
                            .contentTransition(.symbolEffect(.replace))
                            .animation(.snappy, value: manager.isPlaying)
                    }
                    .buttonStyle(.adaptiveGlass)

                    AppleMusicSkipButton(isForward: true) {
                        manager.nextTrack()
                    }
                }
                .padding(.top, 6)
            }
        }
    }
}

// MARK: - Progress Bar

struct ProgressBar: View {
    let progress: Double
    var trackHeight: CGFloat = 4
    var knobSize: CGFloat = 10
    var onSeek: ((Double) -> Void)? = nil

    @State private var dragProgress: Double?
    @State private var isHovering = false

    var body: some View {
        GeometryReader { geometry in
            let isActive = isHovering || dragProgress != nil
            // Native Apple expansion: track swells to 200% thickness on active interaction
            let dynamicHeight = isActive ? trackHeight * 2 : trackHeight
            let displayedProgress = min(max(dragProgress ?? progress, 0), 1)

            ZStack {
                ZStack(alignment: .leading) {
                    // Inactive glass track
                    RoundedRectangle(cornerRadius: dynamicHeight / 2, style: .continuous)
                        .fill(Color.white.opacity(0.2))
                        .frame(height: dynamicHeight)

                    // Active luminous filled track
                    RoundedRectangle(cornerRadius: dynamicHeight / 2, style: .continuous)
                        .fill(Color.white.opacity(0.85))
                        .frame(width: max(0, geometry.size.width * CGFloat(displayedProgress)), height: dynamicHeight)
                        .animation(Constants.progressBar, value: displayedProgress)
                }
                .frame(height: dynamicHeight)
                // Fluid elastic spring that universally morphs the track height
                .animation(.spring(response: 0.35, dampingFraction: 0.6, blendDuration: 0), value: isActive)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .contentShape(Rectangle())
            .onHover { hovering in
                isHovering = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard onSeek != nil, geometry.size.width > 0 else { return }
                        let nextProgress = min(max(value.location.x / geometry.size.width, 0), 1)
                        dragProgress = nextProgress
                    }
                    .onEnded { value in
                        guard let onSeek, geometry.size.width > 0 else { return }
                        let nextProgress = min(max(value.location.x / geometry.size.width, 0), 1)
                        dragProgress = nil
                        onSeek(nextProgress)
                    }
            )
        }
        .frame(height: max(knobSize, 16))
    }
}
