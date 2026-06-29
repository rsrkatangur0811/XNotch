import SwiftUI

struct SettingsToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
                configuration.isOn.toggle()
            }
        } label: {
            HStack {
                configuration.label
                    .font(.system(size: 13))

                Spacer(minLength: 12)

                toggle(for: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggle(for isOn: Bool) -> some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(isOn ? Color(red: 0.13, green: 0.57, blue: 0.96) : Color.white.opacity(0.14))
            .frame(width: 44, height: 24)
            .overlay(alignment: isOn ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isOn ? Color(white: 0.92) : Color.white.opacity(0.32))
                    .frame(width: 20, height: 20)
                    .padding(2)
            }
            .accessibilityHidden(true)
    }
}
