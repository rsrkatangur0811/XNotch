import Foundation

enum HomeWidgetSelection: Hashable, Identifiable {
    case none
    case module(ModuleType)

    init(rawValue: String) {
        if rawValue == "none" {
            self = .none
        } else if let module = ModuleType(rawValue: rawValue) {
            self = .module(module)
        } else {
            self = .none
        }
    }

    var id: String { rawValue }

    var rawValue: String {
        switch self {
        case .none:
            return "none"
        case .module(let module):
            return module.rawValue
        }
    }

    @MainActor
    var displayName: String {
        switch self {
        case .none:
            return "None"
        case .module(.nowPlaying):
            return "Media Player"
        case .module(let module):
            return module.displayName
        }
    }

    var iconName: String {
        switch self {
        case .none:
            return "minus"
        case .module(let module):
            return module.iconName
        }
    }
}

struct HomeWidgetOption: Identifiable, Hashable {
    let selection: HomeWidgetSelection
    let label: String
    let iconName: String

    var id: String { selection.id }
}
