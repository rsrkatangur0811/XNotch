import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

struct IslandContainerView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceTransparency) private var accessibilityReduceTransparency
    @ObservedObject private var nowPlayingManager = NowPlayingManager.shared
    @State private var isHoveringIslandSurface = false
    @State private var isHoveringPreviousButton = false
    @State private var isHoveringNextButton = false
    @State private var isShelfDropTargeted = false
    @State private var shelfDragEndWorkItem: DispatchWorkItem?
    @State private var lastExpandedState: IslandState = .expanded
    @Namespace private var nowPlayingNS
    private let hoverValidationTimer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        // No GeometryReader — just like NotchDrop. The surface sizes
        // itself from appState. Transparent areas around the surface
        // are truly empty (alpha=0), so macOS passes clicks through.
        ZStack(alignment: .top) {
            islandSurface

            if showModuleCycler {
                moduleCyclerOverlay
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: isShelfDropTargeted) { _, isTargeted in
            handleShelfDropTargetChange(isTargeted)
        }
        .onChange(of: showModuleCycler) { _, isVisible in
            guard !isVisible else { return }
            setCycleButtonHover(false, forward: false)
            setCycleButtonHover(false, forward: true)
        }
        .onReceive(hoverValidationTimer) { _ in
            validateHoverState()
        }
        .onChange(of: appState.currentState) { oldState, newState in
            if oldState != .compact {
                lastExpandedState = oldState
            }
        }
    }

    // MARK: - Surface

    private var islandSurface: some View {
        let surfaceSize = appState.currentSize
        let isCompact = appState.currentState == .compact
        
        let palette: [Color] = {
            let colors = nowPlayingManager.dominantPalette
            if !colors.isEmpty, !nowPlayingManager.title.isEmpty {
                return colors.map { Color(nsColor: $0) }
            }
            // Fallback to legacy single color
            if let nsColor = nowPlayingManager.albumArtColor, !nowPlayingManager.title.isEmpty {
                return [Color(nsColor: nsColor)]
            }
            return []
        }()

        return ZStack(alignment: .top) {
            islandBackdrop(palette: palette, isCompact: isCompact)

            islandContent
                .frame(width: surfaceSize.width, height: surfaceSize.height, alignment: .top)

            // Thin top-edge mask — very gentle fade above all content to hide physical notch boundary
            VStack(spacing: 0) {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.5), location: 0.0),
                        .init(color: .black.opacity(0.25), location: 0.2),
                        .init(color: .black.opacity(0.12), location: 0.4),
                        .init(color: .black.opacity(0.05), location: 0.6),
                        .init(color: .black.opacity(0.02), location: 0.8),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 50)
                
                Spacer(minLength: 0)
            }
            .frame(width: surfaceSize.width, height: surfaceSize.height)
            .clipShape(islandShape)
            .allowsHitTesting(false)
            .opacity(isCompact ? 0.0 : 1.0)
            .animation(.linear(duration: 0.12), value: isCompact)
        }
        .frame(width: surfaceSize.width, height: surfaceSize.height)
        .clipShape(islandShape)
        .overlay {
            if appState.shelfEnabled && isShelfDropTargeted {
                islandShape
                    .stroke(Color.accentColor.opacity(0.92), style: StrokeStyle(lineWidth: 3, dash: [10]))
                    .padding(1)
            }
        }
        .padding(.horizontal, 32)
        .padding(.bottom, 48)
        .compositingGroup()
        .shadow(
            color: .black.opacity(ambientShadowOpacity),
            radius: ambientShadowRadius,
            y: ambientShadowYOffset
        )
        .shadow(
            color: .black.opacity(keyShadowOpacity),
            radius: keyShadowRadius,
            y: keyShadowYOffset
        )
        .contentShape(Rectangle())
        .modifier(IslandSurfaceSwipeModifier(
            enabled: appState.islandSurfaceSwipeEnabled,
            onTrackpad: { handleHorizontalSwipe($0) },
            onDragEnded: { handleSwipe(value: $0) }
        ))
        .onContinuousHover(coordinateSpace: .local) { phase in
            handleSurfaceHover(phase: phase, surfaceSize: surfaceSize)
        }
        .onTapGesture {
            handleSurfaceTap()
        }
        .gesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in
                    AppDelegate.showSettingsWindow()
                }
        )
        .onDrop(of: ShelfStore.acceptedDropTypes, isTargeted: $isShelfDropTargeted) { providers in
            guard appState.shelfEnabled else { return false }
            return ShelfStore.shared.handleDrop(providers: providers) { addedCount in
                guard addedCount > 0 else { return }
                shelfDragEndWorkItem?.cancel()
                shelfDragEndWorkItem = nil
                appState.presentShelfAfterDrop()
            }
        }

    }

    // MARK: - Content

    @ViewBuilder
    private var islandContent: some View {
        if appState.currentState == .compact {
            CompactView(namespace: nowPlayingNS)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .opacity(compactContentOpacity)
                .transition(
                    .asymmetric(
                        insertion: .opacity.animation(Constants.contentReveal),
                        removal: .modifier(
                            active: DynamicIslandContentTransition(opacity: 0, scale: 0.95, yOffset: 0, blur: 5),
                            identity: DynamicIslandContentTransition.identity
                        ).animation(Constants.contentDismiss)
                    )
                )
        } else {
            expandedIslandLayout
                .transition(
                    .asymmetric(
                        insertion: .modifier(
                            active: DynamicIslandContentTransition(opacity: 0, scale: 0.985, yOffset: -6, blur: 4),
                            identity: DynamicIslandContentTransition.identity
                        )
                        .animation(Constants.contentReveal),
                        removal: .modifier(
                            active: DynamicIslandContentTransition(opacity: 0, scale: 0.995, yOffset: -4, blur: 2),
                            identity: DynamicIslandContentTransition.identity
                        )
                        .animation(Constants.contentDismiss)
                    )
                )
                .environment(\.nowPlayingNamespace, nowPlayingNS)
        }
    }

    // MARK: - Shape

    private var islandShape: PillShape {
        PillShape(
            topLeadingRadius: appState.currentTopLeadingCornerRadius,
            topTrailingRadius: appState.currentTopTrailingCornerRadius,
            bottomLeadingRadius: appState.currentBottomLeadingCornerRadius,
            bottomTrailingRadius: appState.currentBottomTrailingCornerRadius,
            outwardTopCorners: appState.usesOutwardTopCorners,
            topCutoutWidth: appState.currentTopCutoutWidth,
            topCutoutDepth: appState.currentTopCutoutDepth,
            topCutoutCornerRadius: appState.currentTopCutoutCornerRadius
        )
    }

    // MARK: - Backdrop

    @ViewBuilder
    private func islandBackdrop(palette: [Color], isCompact: Bool) -> some View {
        if isCompact {
            compactIslandBackdrop(palette: palette)
        } else if #available(macOS 26.0, *) {
            ZStack {
                Color.clear
                    .glassEffect(liquidGlass(tintOpacity: 0.12), in: islandShape)

                glassPaletteTint(palette: palette, intensity: 0.16 * liquidGlassOverlayStrength)
                    .blendMode(.plusLighter)
                    .mask(glassColorFalloffMask)

                NoiseOverlay(opacity: 0.035 * liquidGlassOverlayStrength)
                    .blendMode(.screen)

                opaqueToClearScrim
                leadingOpaqueToClearScrim
                contentReadabilityScrim

                glassBottomHighlight

                islandShape
                    .stroke(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.12 * liquidGlassOverlayStrength),
                                .clear
                            ],
                            startPoint: .bottom,
                            endPoint: .top
                        ),
                        lineWidth: 1.5
                    )
                    .blur(radius: 1.0)
                    .offset(y: -1.0)
                    .mask(islandShape)
                    .blendMode(.screen)

                islandShape
                    .stroke(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.24 * liquidGlassOverlayStrength),
                                .white.opacity(0.12 * liquidGlassOverlayStrength),
                                .clear
                            ],
                            startPoint: .bottom,
                            endPoint: .top
                        ),
                        lineWidth: 0.8
                    )
                    .blendMode(.screen)
            }
            .clipShape(islandShape)
            .animation(.easeInOut(duration: 0.9), value: nowPlayingManager.albumArt?.tiffRepresentation)
        } else {
            ZStack {
                islandShape
                    .fill(fallbackGlassMaterial)

                glassPaletteTint(palette: palette, intensity: 0.12 * liquidGlassOverlayStrength)
                    .mask(glassColorFalloffMask)

                NoiseOverlay(opacity: 0.04 * liquidGlassOverlayStrength)
                    .blendMode(.screen)

                opaqueToClearScrim
                leadingOpaqueToClearScrim
                contentReadabilityScrim

                glassBottomHighlight

                islandShape
                    .stroke(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.10 * liquidGlassOverlayStrength),
                                .clear
                            ],
                            startPoint: .bottom,
                            endPoint: .top
                        ),
                        lineWidth: 1.5
                    )
                    .blur(radius: 1.0)
                    .offset(y: -1.0)
                    .mask(islandShape)
                    .blendMode(.screen)

                islandShape
                    .stroke(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.20 * liquidGlassOverlayStrength),
                                .white.opacity(0.10 * liquidGlassOverlayStrength),
                                .clear
                            ],
                            startPoint: .bottom,
                            endPoint: .top
                        ),
                        lineWidth: 0.8
                    )
            }
            .clipShape(islandShape)
            .animation(.easeInOut(duration: 0.9), value: nowPlayingManager.albumArt?.tiffRepresentation)
        }
    }

    @ViewBuilder
    private func compactIslandBackdrop(palette: [Color]) -> some View {
        let hoverReveal = compactLiquidGlassReveal

        if #available(macOS 26.0, *) {
            ZStack {
                islandShape
                    .fill(Color.black)
                    .opacity(1 - hoverReveal)

                Color.clear
                    .glassEffect(liquidGlass(tintOpacity: 0.10), in: islandShape)
                    .opacity(hoverReveal)

                glassPaletteTint(palette: palette, intensity: 0.10 * liquidGlassOverlayStrength)
                    .blendMode(.plusLighter)
                    .mask(compactGlassColorFalloffMask)
                    .opacity(hoverReveal)

                compactNotchCoverScrim
                    .opacity(hoverReveal)

                islandShape
                    .stroke(Color.white.opacity(0.10 * liquidGlassOverlayStrength), lineWidth: 0.6)
                    .blendMode(.screen)
                    .opacity(hoverReveal)
            }
            .clipShape(islandShape)
            .animation(Constants.hoverMorph, value: appState.isHovering)
            .animation(.easeInOut(duration: 0.9), value: nowPlayingManager.albumArt?.tiffRepresentation)
        } else {
            ZStack {
                islandShape
                    .fill(Color.black)
                    .opacity(1 - hoverReveal)

                islandShape
                    .fill(fallbackGlassMaterial)
                    .opacity(hoverReveal)

                glassPaletteTint(palette: palette, intensity: 0.08 * liquidGlassOverlayStrength)
                    .mask(compactGlassColorFalloffMask)
                    .opacity(hoverReveal)

                compactNotchCoverScrim
                    .opacity(hoverReveal)

                islandShape
                    .stroke(Color.white.opacity(0.08 * liquidGlassOverlayStrength), lineWidth: 0.6)
                    .opacity(hoverReveal)
            }
            .clipShape(islandShape)
            .animation(Constants.hoverMorph, value: appState.isHovering)
            .animation(.easeInOut(duration: 0.9), value: nowPlayingManager.albumArt?.tiffRepresentation)
        }
    }

    @available(macOS 26.0, *)
    private func liquidGlass(tintOpacity: Double) -> Glass {
        switch resolvedLiquidGlassIntensity {
        case .system:
            return .regular.tint(.black.opacity(tintOpacity))
        case .clear:
            return .clear
        case .regular:
            return .regular.tint(.black.opacity(tintOpacity))
        }
    }

    private var resolvedLiquidGlassIntensity: LiquidGlassIntensity {
        let preference = LiquidGlassIntensity(rawValue: appState.liquidGlassIntensity) ?? .system
        guard preference == .system else { return preference }
        return accessibilityReduceTransparency ? .regular : .clear
    }

    private var liquidGlassOverlayStrength: Double {
        switch resolvedLiquidGlassIntensity {
        case .system, .regular:
            return 1.0
        case .clear:
            return 0.0
        }
    }

    private var liquidGlassScrimStrength: Double {
        switch resolvedLiquidGlassIntensity {
        case .system, .regular:
            return 1.0
        case .clear:
            return 1.0
        }
    }

    private var contentReadabilityStrength: Double {
        switch resolvedLiquidGlassIntensity {
        case .system, .regular:
            return 0.62
        case .clear:
            return 0.72
        }
    }

    private var fallbackGlassMaterial: Material {
        switch resolvedLiquidGlassIntensity {
        case .system, .regular:
            return .ultraThinMaterial
        case .clear:
            return .thinMaterial
        }
    }

    private func glassPaletteTint(palette: [Color], intensity: Double) -> some View {
        ZStack {
            if palette.count >= 3 {
                RadialGradient(
                    colors: [
                        palette[0].opacity(0.20 * intensity),
                        palette[0].opacity(0.06 * intensity),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: 180
                )

                RadialGradient(
                    colors: [
                        palette[1].opacity(0.16 * intensity),
                        palette[1].opacity(0.05 * intensity),
                        Color.clear
                    ],
                    center: .leading,
                    startRadius: 0,
                    endRadius: 195
                )

                RadialGradient(
                    colors: [
                        palette[2].opacity(0.14 * intensity),
                        palette[2].opacity(0.04 * intensity),
                        Color.clear
                    ],
                    center: .trailing,
                    startRadius: 0,
                    endRadius: 195
                )
            } else if let first = palette.first {
                RadialGradient(
                    colors: [
                        first.opacity(0.18 * intensity),
                        first.opacity(0.055 * intensity),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: 245
                )
            }
        }
        .allowsHitTesting(false)
    }

    private var opaqueToClearScrim: some View {
        let strength = liquidGlassScrimStrength
        return LinearGradient(
            stops: [
                .init(color: .black.opacity(1.0 * strength), location: 0.0),
                .init(color: .black.opacity(1.0 * strength), location: 0.32),
                .init(color: .black.opacity(0.96 * strength), location: 0.44),
                .init(color: .black.opacity(0.82 * strength), location: 0.58),
                .init(color: .black.opacity(0.58 * strength), location: 0.72),
                .init(color: .black.opacity(0.30 * strength), location: 0.88),
                .init(color: .black.opacity(0.10 * strength), location: 0.97),
                .init(color: .clear, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .allowsHitTesting(false)
    }

    private var contentReadabilityScrim: some View {
        let strength = contentReadabilityStrength
        return ZStack {
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.44 * strength), location: 0.0),
                    .init(color: .black.opacity(0.36 * strength), location: 0.34),
                    .init(color: .black.opacity(0.18 * strength), location: 0.66),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.44 * strength), location: 0.0),
                    .init(color: .black.opacity(0.30 * strength), location: 0.22),
                    .init(color: .black.opacity(0.12 * strength), location: 0.48),
                    .init(color: .clear, location: 0.78)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )

            RadialGradient(
                colors: [
                    .black.opacity(0.30 * strength),
                    .black.opacity(0.14 * strength),
                    .clear
                ],
                center: .center,
                startRadius: 24,
                endRadius: 310
            )
        }
        .allowsHitTesting(false)
    }

    private var leadingOpaqueToClearScrim: some View {
        let strength = liquidGlassScrimStrength
        return LinearGradient(
            stops: [
                .init(color: .black.opacity(0.65 * strength), location: 0.0),
                .init(color: .black.opacity(0.62 * strength), location: 0.18),
                .init(color: .black.opacity(0.48 * strength), location: 0.35),
                .init(color: .black.opacity(0.22 * strength), location: 0.52),
                .init(color: .black.opacity(0.06 * strength), location: 0.68),
                .init(color: .clear, location: 0.85)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .allowsHitTesting(false)
    }

    private var glassBottomHighlight: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: .white.opacity(0.06 * liquidGlassOverlayStrength), location: 0.58),
                    .init(color: .white.opacity(0.16 * liquidGlassOverlayStrength), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 42)
            .blendMode(.screen)
        }
        .allowsHitTesting(false)
    }

    private var glassColorFalloffMask: some View {
        LinearGradient(
            stops: [
                .init(color: .white, location: 0.0),
                .init(color: .white, location: 0.40),
                .init(color: .white.opacity(0.58), location: 0.66),
                .init(color: .white.opacity(0.16), location: 0.86),
                .init(color: .clear, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var compactNotchCoverScrim: some View {
        LinearGradient(
            stops: [
                .init(color: .black, location: 0.0),
                .init(color: .black, location: 0.42),
                .init(color: .black.opacity(0.88), location: 0.58),
                .init(color: .black.opacity(0.52), location: 0.76),
                .init(color: .black.opacity(0.16), location: 0.94),
                .init(color: .clear, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .allowsHitTesting(false)
    }

    private var compactLiquidGlassReveal: Double {
        guard appState.currentState == .compact else { return 0 }
        return appState.isHovering ? 1 : 0
    }

    private var compactGlassColorFalloffMask: some View {
        LinearGradient(
            stops: [
                .init(color: .white, location: 0.0),
                .init(color: .white.opacity(0.68), location: 0.56),
                .init(color: .white.opacity(0.22), location: 0.86),
                .init(color: .clear, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }


    // MARK: - Appearance

    private var compactContentOpacity: Double {
        appState.currentState == .compact ? appState.idleOpacity : 1.0
    }

    // Shadows are intentionally disabled in the compact state. The island
    // panel is non-activating and sits in the transparent region around the
    // notch — any non-zero shadow pixel in that transparent region gets
    // captured by the panel's hit test and blocks clicks from reaching apps
    // underneath (see issue #1).
    private var ambientShadowOpacity: Double {
        if appState.currentState == .compact {
            return appState.isHovering ? 0.22 : 0.0
        }
        return appState.currentState == .fullExpanded ? 0.30 : 0.26
    }

    private var ambientShadowRadius: CGFloat {
        if appState.currentState == .compact {
            return appState.isHovering ? 8 : 0
        }
        return appState.currentState == .fullExpanded ? 12 : 10
    }

    private var ambientShadowYOffset: CGFloat {
        if appState.currentState == .compact {
            return appState.isHovering ? 3 : 0
        }
        return appState.currentState == .fullExpanded ? 7 : 5
    }

    private var keyShadowOpacity: Double {
        if appState.currentState == .compact {
            return appState.isHovering ? 0.34 : 0.0
        }
        return appState.currentState == .fullExpanded ? 0.44 : 0.38
    }

    private var keyShadowRadius: CGFloat {
        if appState.currentState == .compact {
            return appState.isHovering ? 14 : 0
        }
        return appState.currentState == .fullExpanded ? 18 : 15
    }

    private var keyShadowYOffset: CGFloat {
        if appState.currentState == .compact {
            return appState.isHovering ? 6 : 0
        }
        return appState.currentState == .fullExpanded ? 12 : 9
    }

    // MARK: - Expanded Layout

    private var expandedIslandLayout: some View {
        let targetState: IslandState = (appState.currentState != .compact) ? appState.currentState : lastExpandedState
        let targetSurfaceSize = appState.size(for: targetState)
        let targetContentSize = appState.contentSize(for: targetState)

        let shoulderHeight = min(appState.contentTopInset(for: targetState), targetSurfaceSize.height)
        let contentWidth = targetContentSize.width
        let contentHeight = max(0, targetSurfaceSize.height - shoulderHeight)

        return VStack(spacing: 0) {
            if appState.hasFullExpandedShoulderBarSpace {
                FullExpandedTopBarView(layout: .shoulder)
                    .environmentObject(appState)
                    .frame(
                        width: contentWidth,
                        height: shoulderHeight,
                        alignment: .top
                    )
            } else {
                Color.clear
                    .frame(height: shoulderHeight)
            }

            ZStack(alignment: .top) {
                currentExpandedContent
            }
                .padding(.horizontal, appState.contentHorizontalPadding)
                .padding(.top, appState.contentTopPadding)
                .padding(.bottom, appState.contentBottomPadding)
                .frame(
                    width: contentWidth,
                    height: contentHeight,
                    alignment: .top
                )

            Spacer(minLength: 0)
        }
        .frame(width: targetContentSize.width, height: targetSurfaceSize.height, alignment: .top)
    }

    @ViewBuilder
    private var currentExpandedContent: some View {
        switch appState.currentState {
        case .compact:
            EmptyView()
        case .expanded:
            ExpandedView()
                .id(expandedContentIdentity)
                .transition(moduleContentTransition)
                .scaleEffect(appState.expandedContentScale, anchor: .top)
                .padding(.top, appState.expandedContentTopOffset)
        case .fullExpanded:
            FullExpandedView()
                .id(expandedContentIdentity)
                .transition(moduleContentTransition)
        }
    }

    private var expandedContentIdentity: String {
        switch appState.currentState {
        case .compact:
            return "compact"
        case .expanded:
            return "expanded.\(appState.activeModule?.rawValue ?? "home")"
        case .fullExpanded:
            return "full.\(appState.fullExpandedSelectedTab.id)"
        }
    }

    private var moduleContentTransition: AnyTransition {
        if appState.animationPhase == .expanding || appState.animationPhase == .fullExpanding {
            return .identity
        }
        
        let distance = appState.contentTransitionDirection * 8
        guard distance != 0 else {
            return .opacity.animation(Constants.contentSwap)
        }

        return .asymmetric(
            insertion: .modifier(
                active: DynamicIslandContentTransition(opacity: 0, scale: 1, xOffset: -distance, blur: 1.5),
                identity: DynamicIslandContentTransition.identity
            ),
            removal: .modifier(
                active: DynamicIslandContentTransition(opacity: 0, scale: 1, xOffset: distance, blur: 1.5),
                identity: DynamicIslandContentTransition.identity
            )
        )
        .animation(Constants.contentSwap)
    }

    // MARK: - Gestures

    private func handleSwipe(value: DragGesture.Value) {
        let horizontal = value.translation.width
        let vertical = value.translation.height
        let velocity = sqrt(pow(value.velocity.width, 2) + pow(value.velocity.height, 2))

        guard velocity > 35 || abs(horizontal) > 14 || abs(vertical) > 18 else { return }

        if abs(horizontal) > abs(vertical) {
            handleHorizontalSwipe(horizontal > 0 ? .right : .left)
        } else {
            if vertical < 0 {
                if appState.currentState != .fullExpanded {
                    appState.open()
                }
            } else {
                appState.dismiss()
            }
        }
    }

    private func handleHorizontalSwipe(_ direction: SwipeDirection) {
        guard !appState.disableTabSwipe else { return }
        
        if appState.currentState == .compact {
            guard compactNowPlayingSwipeEnabled else { return }
            withAnimation(Constants.contentSwap) {
                NowPlayingManager.shared.skipTrack(forward: direction == .left)
            }
        } else if appState.currentState == .expanded && appState.activeBuiltInModule == .nowPlaying {
            NowPlayingManager.shared.skipTrack(forward: direction == .left)
        } else {
            appState.cycleModule(forward: direction == .left)
        }
    }

    private var compactNowPlayingSwipeEnabled: Bool {
        appState.nowPlayingEnabled && !NowPlayingManager.shared.title.isEmpty
    }

    private func handleSurfaceTap() {
        if handleNotificationTapIfNeeded() {
            return
        }

        switch appState.currentState {
        case .compact, .expanded:
            appState.open()
        case .fullExpanded:
            break
        }
    }

    private func handleNotificationTapIfNeeded() -> Bool {
        guard appState.activeBuiltInModule == .notifications,
              let notification = NotificationManager.shared.latestNotification else {
            return false
        }

        if notification.tapAction != nil {
            NotificationManager.shared.activateNotification(notification)
            return true
        }

        if appState.currentState != .fullExpanded {
            appState.setActiveModule(.notifications)
            appState.fullyExpand()
            return true
        }

        return false
    }

    // MARK: - Shelf Drop

    private func handleShelfDropTargetChange(_ isTargeted: Bool) {
        guard appState.shelfEnabled else { return }

        if isTargeted {
            shelfDragEndWorkItem?.cancel()
            shelfDragEndWorkItem = nil
            appState.beginShelfDragPresentation()
            return
        }

        let workItem = DispatchWorkItem {
            guard !isShelfDropTargeted else { return }
            appState.endShelfDragPresentation()
            shelfDragEndWorkItem = nil
        }
        shelfDragEndWorkItem?.cancel()
        shelfDragEndWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: workItem)
    }

    // MARK: - Module Cycler

    private var showModuleCycler: Bool {
        appState.currentState != .compact && enabledModuleCount > 1
    }

    private var enabledModuleCount: Int {
        appState.availableModules.count
    }

    private var moduleCyclerOverlay: some View {
        let windowWidth = appState.windowSize.width
        return AdaptiveGlassContainer {
            HStack {
                moduleCycleButton(systemName: "chevron.left", forward: false)
                Spacer()
                moduleCycleButton(systemName: "chevron.right", forward: true)
            }
            .padding(.horizontal, (Constants.moduleCyclerGutterWidth - Constants.moduleCyclerButtonSize) / 2)
            .padding(.top, appState.currentContentTopInset + Constants.expandedToolbarTopInset)
            .frame(width: windowWidth, height: appState.currentContentFrameHeight, alignment: .center)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .opacity(appState.isHovering ? 1 : 0.78)
        .animation(Constants.contentReveal, value: appState.isHovering)
        .transition(.opacity)
        .allowsHitTesting(appState.currentState != .compact)
    }

    private func moduleCycleButton(systemName: String, forward: Bool) -> some View {
        Button {
            appState.cycleModule(forward: forward)
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white.opacity(0.95))
                .frame(width: Constants.moduleCyclerButtonSize, height: Constants.moduleCyclerButtonSize)
                .adaptiveGlassEffect(.interactive)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .hoverPointer()
        .onHover { hovering in
            setCycleButtonHover(hovering, forward: forward)
        }
        .help(forward ? "Next module" : "Previous module")
    }

    // MARK: - Hover

    private func setIslandSurfaceHover(_ hovering: Bool) {
        guard isHoveringIslandSurface != hovering else { return }
        isHoveringIslandSurface = hovering
        syncHoverState()
    }

    private func handleSurfaceHover(phase: HoverPhase, surfaceSize: CGSize) {
        switch phase {
        case .active(let location):
            setIslandSurfaceHover(true)
            // Proximity: 1.0 at center, 0.0 at edges
            let dx = abs(location.x - surfaceSize.width / 2)
            let dy = abs(location.y - surfaceSize.height / 2)
            let dist = sqrt(pow(dx, 2) + pow(dy, 2))
            let maxDist = sqrt(pow(surfaceSize.width / 2, 2) + pow(surfaceSize.height / 2, 2))
            let proximity = 1.0 - min(dist / maxDist, 1.0)
            
            withAnimation(Constants.hoverMorph) {
                appState.hoverProximity = proximity
            }
        case .ended:
            setIslandSurfaceHover(false)
            withAnimation(Constants.hoverMorph) {
                appState.hoverProximity = 0
            }
        }
    }

    private func setCycleButtonHover(_ hovering: Bool, forward: Bool) {
        if forward {
            guard isHoveringNextButton != hovering else { return }
            isHoveringNextButton = hovering
        } else {
            guard isHoveringPreviousButton != hovering else { return }
            isHoveringPreviousButton = hovering
        }
        syncHoverState()
    }

    private func syncHoverState() {
        appState.handleHoverChange(
            isHoveringIslandSurface || isHoveringPreviousButton || isHoveringNextButton
        )
    }

    private func validateHoverState() {
        guard appState.isHovering else { return }
        guard let islandPanel = NSApp.windows.first(where: { $0 is IslandPanel }) else { return }

        let pointerLocation = NSEvent.mouseLocation
        // Use a generous inset so that a cursor parked at the very top of the
        // screen (which may sit a few pixels above the panel frame) is still
        // considered "hovering". Without this, the 0.5s validation timer
        // force-unhovered the island and triggered an instant dismiss.
        let expandedFrame = islandPanel.frame.insetBy(dx: -20, dy: -20)
        guard !expandedFrame.contains(pointerLocation) else { return }

        isHoveringIslandSurface = false
        isHoveringPreviousButton = false
        isHoveringNextButton = false
        syncHoverState()
    }
}

private struct IslandSurfaceSwipeModifier: ViewModifier {
    let enabled: Bool
    let onTrackpad: (SwipeDirection) -> Void
    let onDragEnded: (DragGesture.Value) -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content
                .onTrackpadSwipe { direction in
                    onTrackpad(direction)
                }
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onEnded { value in
                            onDragEnded(value)
                        }
                )
        } else {
            content
        }
    }
}

// MARK: - Noise Overlay

class NoiseGenerator {
    static let shared = NoiseGenerator()
    let noiseImage: NSImage?
    
    init() {
        let size = CGSize(width: 128, height: 128)
        let filter = CIFilter(name: "CIRandomGenerator")
        if let outputImage = filter?.outputImage {
            let context = CIContext()
            let rect = CGRect(origin: .zero, size: size)
            if let cgImage = context.createCGImage(outputImage, from: rect) {
                self.noiseImage = NSImage(cgImage: cgImage, size: size)
            } else {
                self.noiseImage = nil
            }
        } else {
            self.noiseImage = nil
        }
    }
}

struct NoiseOverlay: View {
    var opacity: Double = 0.04
    
    var body: some View {
        if let image = NoiseGenerator.shared.noiseImage {
            GeometryReader { _ in
                Image(nsImage: image)
                    .resizable(resizingMode: .tile)
                    .blendMode(.screen)
                    .opacity(opacity)
            }
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Liquid Glass Adaptive API

public enum GlassStyle {
    case regular
    case prominent
    case interactive
}

public struct AdaptiveGlassEffectModifier: ViewModifier {
    var style: GlassStyle
    var tint: Color?
    var cornerRadius: CGFloat

    public func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            switch style {
            case .regular:
                content
                    .glassEffect(
                        tint != nil ? .regular.tint(tint!) : .regular,
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
            case .prominent:
                content
                    .glassEffect(
                        tint != nil ? .regular.tint(tint!) : .regular.tint(.white.opacity(0.16)),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
            case .interactive:
                content
                    .glassEffect(
                        tint != nil ? .regular.tint(tint!).interactive() : .regular.interactive(),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
            }
        } else {
            content
                .background(
                    Group {
                        if let tint {
                            tint.opacity(0.15)
                                .background(Material.thin)
                        } else {
                            Rectangle().fill(Material.thin)
                        }
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                )
                .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
        }
    }
}

public extension View {
    func adaptiveGlassEffect(_ style: GlassStyle = .regular, tint: Color? = nil, cornerRadius: CGFloat = 24) -> some View {
        self.modifier(AdaptiveGlassEffectModifier(style: style, tint: tint, cornerRadius: cornerRadius))
    }
}

public struct AdaptiveGlassContainer<Content: View>: View {
    var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer {
                content
            }
        } else {
            content.compositingGroup()
        }
    }
}

public struct AdaptiveGlassButtonStyle: ButtonStyle {
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .adaptiveGlassEffect(.interactive)
            .opacity(configuration.isPressed ? 0.5 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.82 : 1.0)
            .animation(Constants.microPress, value: configuration.isPressed)
    }
}

public extension ButtonStyle where Self == AdaptiveGlassButtonStyle {
    static var adaptiveGlass: AdaptiveGlassButtonStyle { AdaptiveGlassButtonStyle() }
}

private struct DynamicIslandContentTransition: ViewModifier {
    static let identity = DynamicIslandContentTransition()

    var opacity: Double = 1
    var scale: CGFloat = 1
    var xOffset: CGFloat = 0
    var yOffset: CGFloat = 0
    var blur: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .scaleEffect(scale, anchor: .top)
            .offset(x: xOffset, y: yOffset)
            .blur(radius: blur)
    }
}
