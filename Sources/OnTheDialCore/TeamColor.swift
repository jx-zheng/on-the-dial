import Foundation

public enum TeamColor: String, Codable, Equatable, Sendable, CaseIterable, Hashable {
    case amber
    case violet
    case cobalt
    case emerald
    case rose
    case teal
    case gold
    case magenta

    public var displayName: String {
        switch self {
        case .amber: return "Amber"
        case .violet: return "Violet"
        case .cobalt: return "Cobalt"
        case .emerald: return "Emerald"
        case .rose: return "Rose"
        case .teal: return "Teal"
        case .gold: return "Gold"
        case .magenta: return "Magenta"
        }
    }

    public var rgb: BandInk.RGB {
        switch self {
        case .amber: return BandInk.RGB(r: 0.90, g: 0.46, b: 0.16)
        case .violet: return BandInk.RGB(r: 0.47, g: 0.36, b: 0.84)
        case .cobalt: return BandInk.RGB(r: 0.18, g: 0.50, b: 0.92)
        case .emerald: return BandInk.RGB(r: 0.14, g: 0.64, b: 0.44)
        case .rose: return BandInk.RGB(r: 0.88, g: 0.28, b: 0.46)
        case .teal: return BandInk.RGB(r: 0.12, g: 0.60, b: 0.68)
        case .gold: return BandInk.RGB(r: 0.84, g: 0.62, b: 0.12)
        case .magenta: return BandInk.RGB(r: 0.74, g: 0.26, b: 0.72)
        }
    }

    public static func defaultColor(for team: TeamID) -> TeamColor {
        team == .amber ? .amber : .violet
    }
}
