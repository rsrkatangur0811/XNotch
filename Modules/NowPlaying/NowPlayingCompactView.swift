import AppKit
import SwiftUI

struct NowPlayingCompactView: View {
    @EnvironmentObject var appState: AppState
    @ObservedObject private var manager = NowPlayingManager.shared
    var namespace: Namespace.ID?

    var body: some View {
        HStack(spacing: 8) {
            albumHint
            playbackHint
        }
        .frame(maxWidth: .infinity)
    }

    private var compactArtSize: CGFloat {
        appState.usesWideCompactLayout ? 22 : 24
    }

    @ViewBuilder
    private var albumHint: some View {
        AlbumArtView(
            image: manager.albumArt,
            size: compactArtSize,
            cornerRadius: 8
        )
    }

    @ViewBuilder
    private var playbackHint: some View {
        NowPlayingPlaybackCompactButton()
    }
}

// MARK: - Equalizer Bars Animation

final class CompactAudioSpectrumView: NSView {
    private var barLayers: [CAGradientLayer] = []
    private var barScales: [CGFloat] = []
    private var barColor: NSColor = .white
    private let barMinScales: [CGFloat] = [0.34, 0.42, 0.36, 0.46]
    private let barMaxScales: [CGFloat] = [0.82, 0.92, 0.78, 0.88]
    private let barDurations: [CFTimeInterval] = [0.92, 1.18, 1.05, 1.32]

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setupBars()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        setupBars()
    }

    deinit {
        stopAnimating()
    }

    private func setupBars() {
        let barWidth: CGFloat = 2.4
        let barCount = 4
        let spacing: CGFloat = 2.6
        let totalWidth = CGFloat(barCount) * barWidth + CGFloat(barCount - 1) * spacing
        let totalHeight: CGFloat = 14

        frame.size = CGSize(width: totalWidth, height: totalHeight)

        for index in 0..<barCount {
            let xPosition = CGFloat(index) * (barWidth + spacing)
            let maskLayer = CAShapeLayer()
            let barLayer = CAGradientLayer()
            barLayer.frame = CGRect(x: xPosition, y: 0, width: barWidth, height: totalHeight)
            barLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            barLayer.position = CGPoint(x: xPosition + (barWidth / 2), y: totalHeight / 2)
            barLayer.allowsGroupOpacity = false
            barLayer.startPoint = CGPoint(x: 0.5, y: 0)
            barLayer.endPoint = CGPoint(x: 0.5, y: 1)
            barLayer.colors = gradientColors(for: barColor, index: index)
            barLayer.locations = [0, 0.62, 1]

            maskLayer.frame = CGRect(x: 0, y: 0, width: barWidth, height: totalHeight)
            maskLayer.path = NSBezierPath(
                roundedRect: CGRect(x: 0, y: 0, width: barWidth, height: totalHeight),
                xRadius: barWidth / 2,
                yRadius: barWidth / 2
            ).cgPath
            maskLayer.fillColor = NSColor.white.cgColor
            barLayer.mask = maskLayer

            barLayers.append(barLayer)
            barScales.append(barMinScales[index])
            layer?.addSublayer(barLayer)
        }
    }

    func updateBarColor(_ color: NSColor) {
        guard color != barColor else { return }
        barColor = color
        for (index, barLayer) in barLayers.enumerated() {
            barLayer.colors = gradientColors(for: color, index: index)
        }
    }

    func setPlaying(_ isPlaying: Bool) {
        if isPlaying {
            startAnimating()
        } else {
            stopAnimating()
        }
    }

    private func startAnimating() {
        guard !barLayers.contains(where: { $0.animation(forKey: "scaleY") != nil }) else { return }

        for (index, barLayer) in barLayers.enumerated() {
            barLayer.removeAnimation(forKey: "scaleY")
            barLayer.transform = CATransform3DMakeScale(1, barMinScales[index], 1)
            barScales[index] = barMaxScales[index]

            let animation = CABasicAnimation(keyPath: "transform.scale.y")
            animation.fromValue = barMinScales[index]
            animation.toValue = barMaxScales[index]
            animation.duration = barDurations[index]
            animation.beginTime = CACurrentMediaTime() + Double(index) * 0.16
            animation.autoreverses = true
            animation.repeatCount = .infinity
            animation.fillMode = .both
            animation.isRemovedOnCompletion = false
            animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.45, 0, 0.25, 1)

            if #available(macOS 13.0, *) {
                animation.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
            }

            barLayer.add(animation, forKey: "scaleY")
        }
    }

    private func stopAnimating() {
        resetBars()
    }

    private func resetBars() {
        for (index, barLayer) in barLayers.enumerated() {
            barLayer.removeAllAnimations()
            barLayer.transform = CATransform3DMakeScale(1, barMinScales[index], 1)
            barScales[index] = barMinScales[index]
        }
    }

    private func gradientColors(for color: NSColor, index: Int) -> [CGColor] {
        let accent = color.usingColorSpace(.sRGB) ?? .white
        let hueShift = CGFloat(index) * 0.025
        let top = accent.adjusted(hueOffset: hueShift, saturationMultiplier: 1.18, brightnessMultiplier: 1.28, alpha: 0.98)
        let middle = accent.adjusted(hueOffset: hueShift, saturationMultiplier: 1.05, brightnessMultiplier: 1.0, alpha: 0.84)
        let bottom = accent.adjusted(hueOffset: hueShift - 0.018, saturationMultiplier: 0.92, brightnessMultiplier: 0.58, alpha: 0.68)
        return [top.cgColor, middle.cgColor, bottom.cgColor]
    }
}

private extension NSColor {
    func adjusted(
        hueOffset: CGFloat,
        saturationMultiplier: CGFloat,
        brightnessMultiplier: CGFloat,
        alpha: CGFloat
    ) -> NSColor {
        guard let color = usingColorSpace(.sRGB) else {
            return withAlphaComponent(alpha)
        }

        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var sourceAlpha: CGFloat = 0
        color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &sourceAlpha)

        let shiftedHue = (hue + hueOffset).truncatingRemainder(dividingBy: 1)
        return NSColor(
            hue: shiftedHue < 0 ? shiftedHue + 1 : shiftedHue,
            saturation: min(max(saturation * saturationMultiplier, 0.18), 1),
            brightness: min(max(brightness * brightnessMultiplier, 0.28), 1),
            alpha: alpha
        )
    }
}

struct EqualizerBarsView: NSViewRepresentable {
    let isPlaying: Bool
    var barColor: NSColor = .white

    func makeNSView(context: Context) -> CompactAudioSpectrumView {
        let spectrumView = CompactAudioSpectrumView()
        spectrumView.updateBarColor(barColor)
        spectrumView.setPlaying(isPlaying)
        return spectrumView
    }

    func updateNSView(_ nsView: CompactAudioSpectrumView, context: Context) {
        nsView.updateBarColor(barColor)
        nsView.setPlaying(isPlaying)
    }
}

struct NowPlayingPlaybackCompactButton: View {
    @ObservedObject private var manager = NowPlayingManager.shared
    @State private var isHovering = false

    var body: some View {
        Button {
            AppState.shared.beginCompactControlInteraction()
            manager.togglePlayPause()
        } label: {
            Group {
                if manager.isPlaying {
                    if isHovering {
                        Image(systemName: "pause.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white.opacity(0.95))
                            .frame(width: 18, height: 18)
                            .contentTransition(.symbolEffect(.replace))
                            .animation(.snappy, value: manager.isPlaying)
                    } else {
                        EqualizerBarsView(
                            isPlaying: true,
                            barColor: manager.albumArtColor ?? .white
                        )
                        .frame(width: 20, height: 16)
                    }
                } else {
                    Image(systemName: "play.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white.opacity(0.9))
                        .frame(width: 18, height: 18)
                        .contentTransition(.symbolEffect(.replace))
                        .animation(.snappy, value: manager.isPlaying)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverPointer()
        .onHover { hovering in
            isHovering = hovering
        }
    }
}
