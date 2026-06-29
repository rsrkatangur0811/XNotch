import SwiftUI
import AppKit
import Combine

// MARK: - Sidebar Organization

enum SettingsTabGroup: String, CaseIterable, Identifiable {
    case core
    case modules
    case integrations
    case advanced

    var id: String { rawValue }

    var title: String? {
        switch self {
        case .core:         return "Core"
        case .modules:      return "Modules"
        case .integrations: return "Integrations"
        case .advanced:     return "Advanced"
        }
    }
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case appearance
    case modules
    case advanced

    var id: String { rawValue }

    var group: SettingsTabGroup {
        switch self {
        case .general, .appearance: return .core
        case .modules:               return .modules
        case .advanced:              return .advanced
        }
    }

    var title: String {
        switch self {
        case .general:    return "General"
        case .appearance: return "Appearance"
        case .modules:    return "Modules"
        case .advanced:   return "Advanced"
        }
    }

    var systemImage: String {
        switch self {
        case .general:    return "gear"
        case .appearance: return "paintpalette"
        case .modules:    return "square.grid.2x2"
        case .advanced:   return "wrench.and.screwdriver"
        }
    }

    var tint: Color {
        switch self {
        case .general:    return .blue
        case .appearance: return .pink
        case .modules:    return .purple
        case .advanced:   return .gray
        }
    }
}

// MARK: - Highlighting logic (from Atoll)

final class SettingsHighlightCoordinator: ObservableObject {
    @Published var activeHighlightID: String?
    private var clearWorkItem: DispatchWorkItem?

    func activateHighlight(id: String) {
        activeHighlightID = id
        clearWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard self?.activeHighlightID == id else { return }
            self?.activeHighlightID = nil
        }
        clearWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: workItem)
    }
}

// MARK: - SettingsView Implementation

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab: SettingsTab = .general
    @State private var searchText: String = ""
    @StateObject private var highlightCoordinator = SettingsHighlightCoordinator()

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 12) {
                SettingsSidebarSearchBar(
                    text: $searchText,
                    suggestions: searchSuggestions,
                    onSuggestionSelected: handleSearchSuggestionSelection
                )
                .padding(.horizontal, 12)
                .padding(.top, 12)

                Divider()
                    .padding(.horizontal, 12)

                List(selection: $selectedTab) {
                    ForEach(groupedFilteredTabs, id: \.group) { section in
                        Section {
                            ForEach(section.tabs) { tab in
                                NavigationLink(value: tab) {
                                    sidebarRow(for: tab)
                                }
                            }
                        } header: {
                            if let title = section.group.title {
                                Text(title)
                            }
                        }
                    }
                }
                .listStyle(SidebarListStyle())
                .frame(minWidth: 200)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .toolbar(removing: .sidebarToggle)
                .navigationSplitViewColumnWidth(min: 200, ideal: 210, max: 240)
                .environment(\.defaultMinListRowHeight, 44)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar(removing: .sidebarToggle)
        .toolbar { toolbarSpacingShim }
        .environmentObject(highlightCoordinator)
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .tint(.blue)
        .frame(width: 700, height: 600)
        .preferredColorScheme(.dark)
        .background {
            ZStack {
                Color(red: 0.08, green: 0.08, blue: 0.09) // Deeper, more "premium" dark
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.ultraThinMaterial)
            }
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch selectedTab {
        case .general:    GeneralSettingsView()
        case .modules:    ModuleSettingsView()
        case .appearance: AppearanceSettingsView()
        case .advanced:   AdvancedSettingsView()
        }
    }

    // MARK: - Sidebar Components

    private var groupedFilteredTabs: [(group: SettingsTabGroup, tabs: [SettingsTab])] {
        let filtered = filteredTabs
        var result: [(group: SettingsTabGroup, tabs: [SettingsTab])] = []
        for group in SettingsTabGroup.allCases {
            let tabs = filtered.filter { $0.group == group }
            if !tabs.isEmpty {
                result.append((group: group, tabs: tabs))
            }
        }
        return result
    }

    private var filteredTabs: [SettingsTab] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty { return SettingsTab.allCases }
        return SettingsTab.allCases.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    private var searchSuggestions: [SettingsSearchEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return SettingsTab.allCases.filter {
            $0.title.localizedCaseInsensitiveContains(query)
        }.map { SettingsSearchEntry(tab: $0, title: $0.title) }
    }

    private func handleSearchSuggestionSelection(_ suggestion: SettingsSearchEntry) {
        selectedTab = suggestion.tab
        searchText = ""
    }

    @ViewBuilder
    private func sidebarIcon(for tab: SettingsTab) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        tab.tint.opacity(1),
                        tab.tint.opacity(0.7)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: 26, height: 26)
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.7)
                    .blendMode(.plusLighter)
            }
            .shadow(color: tab.tint.opacity(0.35), radius: 2, x: 0, y: 1)
            .overlay {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
    }

    @ViewBuilder
    private func sidebarRow(for tab: SettingsTab) -> some View {
        HStack(spacing: 10) {
            sidebarIcon(for: tab)
            Text(tab.title)
        }
        .padding(.vertical, 4)
    }


    @ToolbarContentBuilder
    private var toolbarSpacingShim: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Color.clear
                .frame(width: 96, height: 32)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Search Components

struct SettingsSearchEntry: Identifiable {
    let tab: SettingsTab
    let title: String
    var id: String { "\(tab.rawValue)-\(title)" }
}

struct SettingsSidebarSearchBar: View {
    @Binding var text: String
    let suggestions: [SettingsSearchEntry]
    let onSuggestionSelected: (SettingsSearchEntry) -> Void

    @FocusState private var isFocused: Bool
    @State private var hoveredSuggestionID: String?

    var body: some View {
        VStack(spacing: 6) {
            searchField
            if showSuggestions {
                suggestionList
            }
        }
    }

    private var showSuggestions: Bool {
        isFocused && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !suggestions.isEmpty
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.secondary)

            TextField("Search Settings", text: $text)
                .textFieldStyle(.plain)
                .focused($isFocused)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.03))
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.08))
        )
    }

    private var suggestionList: some View {
        VStack(spacing: 0) {
            ForEach(suggestions) { suggestion in
                Button {
                    onSuggestionSelected(suggestion)
                    isFocused = false
                } label: {
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(suggestion.tab.tint)
                            .frame(width: 28, height: 28)
                            .overlay {
                                Image(systemName: suggestion.tab.systemImage)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.white)
                            }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(suggestion.title)
                                .font(.system(size: 13, weight: .semibold))
                            Text(suggestion.tab.title)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(hoveredSuggestionID == suggestion.id ? Color.white.opacity(0.08) : Color.clear)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    hoveredSuggestionID = hovering ? suggestion.id : nil
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.08))
        )
    }
}

// MARK: - Shared Components

struct StepperField: View {
    @Binding var value: Double
    let step: Double
    let range: ClosedRange<Double>
    let label: (Double) -> String

    var body: some View {
        HStack(spacing: 0) {
            Button {
                value = max(range.lowerBound, value - step)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(value <= range.lowerBound)

            Text(label(value))
                .font(.system(size: 12, design: .monospaced))
                .frame(minWidth: 44, alignment: .center)

            Button {
                value = min(range.upperBound, value + step)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(value >= range.upperBound)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(Color(white: 1, opacity: 0.22), lineWidth: 1)
        )
    }
}
