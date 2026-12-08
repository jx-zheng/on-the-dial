import Foundation

/// When each reveal sound starts, in seconds from the start of the cue.
/// The gaps are longer than the bundled clips, so the tones do not stack.
public enum RevealCue {
    public static let whoosh: Double = 0
    public static let chime: Double = 0.23
    public static let result: Double = 0.48
    public static let win: Double = 0.73
}
