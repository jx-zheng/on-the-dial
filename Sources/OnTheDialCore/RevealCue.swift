import Foundation

/// When each reveal sound starts, in seconds from the start of the cue.
public enum RevealCue {
    public static let whoosh: Double = 0
    public static let chime: Double = 0.23
    public static let result: Double = 0.48
    public static let miss: Double = 0.24
    public static let win: Double = 0.98
    public static let fireworks: [Double] = [1.22, 1.62, 2.05]
}
