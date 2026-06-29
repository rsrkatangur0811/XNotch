import SwiftUI

/// Reproduces the Apple Music layered conveyor-belt animation for Next/Previous buttons
/// using a 2-icon ID-swapping technique with asymmetric transitions and a squish effect.
///
/// The forward direction pushes icons left→right; backward rotates the entire view 180°
/// so the same transitions naturally reverse to right→left.
struct AppleMusicSkipButton: View {
    let isForward: Bool
    var iconSize: CGFloat = 14
    let action: () -> Void

    @State private var id0 = "0-on"
    @State private var id1 = "1-on"
    @State private var animating = 0
    @State private var scale: CGFloat = 1.0

    var body: some View {
        Button(action: performSkip) {
            HStack(spacing: iconSize * -0.25) {
                Image(systemName: "play.fill")
                    .id(id0)
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: .leading)
                                .combined(with: .scale(scale: 0.0, anchor: .leading)),
                            removal: .slide
                        )
                        .combined(with: .opacity)
                    )

                Image(systemName: "play.fill")
                    .id(id1)
                    .transition(
                        .asymmetric(
                            insertion: .slide,
                            removal: .move(edge: .trailing)
                                .combined(with: .scale(scale: 0.0, anchor: .trailing))
                        )
                        .combined(with: .opacity)
                    )
            }
            .rotationEffect(.degrees(isForward ? 0 : 180))
            .scaleEffect(scale)
            .font(.system(size: iconSize))
            .foregroundColor(.white)
            .frame(width: iconSize * 2.8, height: iconSize * 1.7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onChange(of: animating) { _, newValue in
            if newValue < 0 { animating = 0 }
        }
    }

    private func performSkip() {
        // Guard against overlapping animations
        guard animating == 0 else { return }

        // Conveyor-belt slide
        withAnimation(.bouncy, completionCriteria: .removed) {
            animating += 1
            id0 = (id0 == "0-on") ? "0-off" : "0-on"
            id1 = (id1 == "1-on") ? "1-off" : "1-on"
        } completion: {
            animating -= 1
        }

        // Squish feedback
        withAnimation(.easeInOut(duration: 0.1), completionCriteria: .removed) {
            animating += 1
            scale = 0.85
        } completion: {
            withAnimation(.easeInOut(duration: 0.1), completionCriteria: .removed) {
                scale = 1.0
            } completion: {
                animating -= 1
            }
        }

        action()
    }
}
