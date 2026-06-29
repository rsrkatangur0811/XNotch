import SwiftUI

/// A Dynamic Island-style inline HUD that shows volume/brightness changes
/// split across the notch — icon on the left, slider on the right.
struct CompactHUDOverlay: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        if appState.compactHUDType != nil {
            SystemHUDCompactView()
                .environmentObject(appState)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
        }
    }
}
