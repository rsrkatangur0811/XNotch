import SwiftUI
import AppKit
import CoreGraphics

struct AlbumArtView: View {
    let image: NSImage?
    var size: CGFloat = 56
    var cornerRadius: CGFloat? = nil
    var showBadge: Bool = true
    @ObservedObject private var manager = NowPlayingManager.shared
    @Environment(\.nowPlayingNamespace) var namespace

    /// Glow is only shown for album art at or above this size threshold.
    private var showGlow: Bool { size >= 48 }

    var body: some View {
        ZStack {
            // Glow layers (behind the art)
            if showGlow, let image {
                artGlow(image: image)
            }

            // Main album art
            Group {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .saturation(1.15)
                        .ifLet(namespace) { view, ns in
                            view.matchedGeometryEffect(id: "np.artwork", in: ns)
                        }
                } else {
                    ZStack {
                        Color.white.opacity(0.1)
                        Image(systemName: "music.note")
                            .font(.system(size: size * 0.4))
                            .foregroundColor(.white.opacity(0.4))
                    }
                }
            }
            .id(image?.hash ?? 0)
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: resolvedCornerRadius, style: .continuous))
            .overlay {
                // SwiftUI macOS clipShape anti-aliasing artifact fix
                RoundedRectangle(cornerRadius: resolvedCornerRadius, style: .continuous)
                    .stroke(Color.black.opacity(0.15), lineWidth: 0.5)
            }
            
            // Badge placed in ZStack with manual alignment to ensure flush edge
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    sourceAppBadge
                }
            }
            .frame(width: size, height: size)
            
            // Outer shadow for the whole album art
            .shadow(color: .black.opacity(0.6), radius: 12, y: 6)
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: image)
        .frame(width: size, height: size)
    }

    private var resolvedCornerRadius: CGFloat {
        cornerRadius ?? size * 0.15
    }

    private var badgeSize: CGFloat {
        max(14, min(22, size * 0.20))
    }

    @ViewBuilder
    private var sourceAppBadge: some View {
        if showBadge, size >= 22, let icon = manager.sourceAppIcon {
            Image(nsImage: icon)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: badgeSize, height: badgeSize)
                .clipShape(RoundedRectangle(cornerRadius: resolvedCornerRadius * (badgeSize / size), style: .continuous))
                .compositingGroup()
                // Soft shadow casting onto the album art
                .shadow(color: .black.opacity(0.4), radius: 4, x: -1, y: -1)
                // Use offset to nudge it perfectly into the corner, overriding default alignment padding
                .offset(x: 1.5, y: 1.5)
        }
    }

    // MARK: - Glow Layers

    @ViewBuilder
    private func artGlow(image: NSImage) -> some View {
        ZStack {
            // Primary glow: blurred copy clipped to circle — no rectangular edges possible
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .scaleEffect(1.35)
                .blur(radius: size * 0.3)
                .saturation(1.6)
                .opacity(0.55)
                .blendMode(.screen)

            // Quadrant color accents: very subtle directional reinforcement
            if let q = manager.quadrantColors {
                ZStack {
                    quadrantAccent(color: Color(nsColor: q.topLeading), alignment: .topLeading)
                    quadrantAccent(color: Color(nsColor: q.topTrailing), alignment: .topTrailing)
                    quadrantAccent(color: Color(nsColor: q.bottomLeading), alignment: .bottomLeading)
                    quadrantAccent(color: Color(nsColor: q.bottomTrailing), alignment: .bottomTrailing)
                }
                .blur(radius: size * 0.15)
                .blendMode(.screen)
            }
        }
        .frame(width: size * 2.0, height: size * 2.0)
        .allowsHitTesting(false)
    }

    private func quadrantAccent(color: Color, alignment: Alignment) -> some View {
        let center: UnitPoint = {
            switch alignment {
            case .topLeading: return .topLeading
            case .topTrailing: return .topTrailing
            case .bottomLeading: return .bottomLeading
            case .bottomTrailing: return .bottomTrailing
            default: return .center
            }
        }()

        return RadialGradient(
            colors: [
                color.opacity(0.12),
                color.opacity(0.04),
                Color.clear
            ],
            center: center,
            startRadius: 0,
            endRadius: size * 0.75
        )
    }
}

extension NSImage {
    func averageColor(completion: @escaping (NSColor?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let cgImage = self.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }

            let width = cgImage.width
            let height = cgImage.height
            let totalPixels = width * height

            guard totalPixels > 0,
                  let context = CGContext(
                    data: nil,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }

            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

            guard let data = context.data else {
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }

            let pointer = data.bindMemory(to: UInt32.self, capacity: totalPixels)
            var totalRed: UInt64 = 0
            var totalGreen: UInt64 = 0
            var totalBlue: UInt64 = 0

            for index in 0..<totalPixels {
                let color = pointer[index]
                totalRed += UInt64(color & 0xFF)
                totalGreen += UInt64((color >> 8) & 0xFF)
                totalBlue += UInt64((color >> 16) & 0xFF)
            }

            let averageRed = CGFloat(totalRed) / CGFloat(totalPixels) / 255.0
            let averageGreen = CGFloat(totalGreen) / CGFloat(totalPixels) / 255.0
            let averageBlue = CGFloat(totalBlue) / CGFloat(totalPixels) / 255.0

            let minimumBrightness: CGFloat = 0.5
            let isNearBlack = averageRed < 0.03 && averageGreen < 0.03 && averageBlue < 0.03

            let finalColor: NSColor
            if isNearBlack {
                finalColor = NSColor(white: minimumBrightness, alpha: 1.0)
            } else {
                var color = NSColor(red: averageRed, green: averageGreen, blue: averageBlue, alpha: 1.0)
                var hue: CGFloat = 0
                var saturation: CGFloat = 0
                var brightness: CGFloat = 0
                var alpha: CGFloat = 0

                color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)

                if brightness < minimumBrightness {
                    let saturationScale = brightness / minimumBrightness
                    color = NSColor(
                        hue: hue,
                        saturation: saturation * saturationScale,
                        brightness: minimumBrightness,
                        alpha: alpha
                    )
                }

                finalColor = color
            }

            DispatchQueue.main.async {
                completion(finalColor)
            }
        }
    }
}
