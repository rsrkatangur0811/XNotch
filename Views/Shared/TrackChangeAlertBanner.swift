import SwiftUI

/// A polished track-change alert banner with edge-fade marquee scrolling.
/// Renders centered text if it fits; auto-scrolls left if the text overflows.
struct TrackChangeAlertBanner: View {
    let title: String
    let artist: String

    @State private var textWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 0
    @State private var scrollOffset: CGFloat = 0
    @State private var appeared = false

    private var displayText: String {
        if artist.isEmpty { return title }
        return "\(title)  ·  \(artist)"
    }

    private var overflows: Bool {
        textWidth > containerWidth && containerWidth > 0
    }

    private let fadeWidth: CGFloat = 24

    var body: some View {
        GeometryReader { geo in
            let cw = geo.size.width
            ZStack {
                // Hidden measurer — captures intrinsic text width
                textLabel
                    .fixedSize()
                    .hidden()
                    .background(
                        GeometryReader { tGeo in
                            Color.clear
                                .onAppear {
                                    containerWidth = cw
                                    textWidth = tGeo.size.width
                                }
                                .onChange(of: title) { _ in
                                    textWidth = tGeo.size.width
                                }
                        }
                    )

                // Visible layer
                if overflows {
                    TimelineView(.animation) { timeline in
                        let scrollDistance = textWidth + 40
                        let duration = max(1.0, Double(scrollDistance) / 30.0) // ~30pt per second
                        let time = timeline.date.timeIntervalSinceReferenceDate
                        let offset = -(time.truncatingRemainder(dividingBy: duration) / duration) * scrollDistance

                        HStack(spacing: 40) {
                            textLabel.fixedSize()
                            textLabel.fixedSize()
                        }
                        .offset(x: offset)
                        .frame(width: cw, alignment: .leading)
                    }
                    // Edge fade mask
                    .mask(
                        HStack(spacing: 0) {
                            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                                .frame(width: fadeWidth)
                            Rectangle().fill(Color.black)
                            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: fadeWidth)
                        }
                    )
                } else {
                    textLabel
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(width: cw, height: geo.size.height)
            .onChange(of: cw) { _, newWidth in
                containerWidth = newWidth
            }
        }
        .frame(height: 18)
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .padding(.top, 2)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.35)) {
                appeared = true
            }
        }
    }

    private var textLabel: some View {
        Text(displayText)
            .font(.custom("Sixta-Medium", size: 12))
            .foregroundStyle(.white.opacity(0.7))
    }
}
