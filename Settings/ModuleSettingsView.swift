import SwiftUI

struct ModuleSettingsView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Form {
            Section(header: Text("Media & HUD")) {
                Toggle("Now Playing", isOn: $appState.nowPlayingEnabled)
                Toggle("Volume HUD", isOn: $appState.volumeHUDEnabled)
            }

            Section(header: Text("System")) {
                Toggle("Battery", isOn: $appState.batteryEnabled)
                Toggle("Shelf", isOn: $appState.shelfEnabled)
                Toggle("Auto-open Shelf on Drop", isOn: $appState.shelfAutoOpenOnDrop)
                Toggle("Connectivity", isOn: $appState.connectivityEnabled)
            }

            Section(header: Text("Information")) {
                Toggle("Calendar", isOn: $appState.calendarEnabled)
                Toggle("Weather", isOn: $appState.weatherEnabled)
                
                if appState.weatherEnabled {
                    Group {
                        HStack {
                            Text("Temperature Unit")
                                .font(.system(size: 13))
                            Spacer()
                            Picker("", selection: $appState.temperatureUnit) {
                                Text("°C").tag(TemperatureUnit.celsius)
                                Text("°F").tag(TemperatureUnit.fahrenheit)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 90)
                        }

                        Picker("Primary Metric", selection: $appState.weatherPrimaryMetric) {
                            ForEach(WeatherMetric.allCases) { metric in
                                Text(metric.title).tag(metric)
                            }
                        }
                        .font(.system(size: 13))
                    }
                    .padding(.leading, 16)
                }
                
                Toggle("Notifications", isOn: $appState.notificationsEnabled)
            }

            Section(header: Text("Productivity")) {
                Toggle("Teleprompter", isOn: $appState.teleprompterEnabled)
                Toggle("Window Manager", isOn: $appState.windowManagerEnabled)
                
                HStack {
                    Text("Script")
                        .font(.system(size: 13))
                    Spacer()
                    Button("Edit Script…") {
                        TeleprompterScriptEditorWindowController.show()
                    }
                    .font(.system(size: 12))
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Modules")
        .toolbar {
            Button("Quit app") {
                NSApp.terminate(nil)
            }
            .controlSize(.extraLarge)
        }
    }
}
