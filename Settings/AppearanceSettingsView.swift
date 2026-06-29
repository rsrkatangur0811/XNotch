import SwiftUI

struct AppearanceSettingsView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section(header: Text("Shape"), footer: Text("Visual geometry for the island container")) {
                HStack {
                    Text("Corner Radius").font(.system(size: 13))
                    Spacer()
                    StepperField(
                        value: $appState.cornerRadius,
                        step: 1,
                        range: 8...30
                    ) { "\(Int($0))" }
                }
            }

            Section(header: Text("Opacity"), footer: Text("Visibility strength when idle")) {
                HStack {
                    Text("Idle Opacity").font(.system(size: 13))
                    Spacer()
                    StepperField(
                        value: $appState.idleOpacity,
                        step: 0.05,
                        range: 0.1...1.0
                    ) { "\(Int(($0 * 100).rounded()))%" }
                }
            }

            Section(header: Text("Liquid Glass"), footer: Text("System follows the OS transparency setting")) {
                Picker("Intensity", selection: $appState.liquidGlassIntensity) {
                    ForEach(LiquidGlassIntensity.allCases) { intensity in
                        Text(intensity.title).tag(intensity.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Appearance")
        .toolbar {
            Button("Quit app") {
                NSApp.terminate(nil)
            }
            .controlSize(.extraLarge)
        }
    }
}
