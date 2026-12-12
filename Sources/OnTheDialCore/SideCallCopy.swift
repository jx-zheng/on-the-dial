import Foundation

/// Wording for the side-call screen. The call is about the hidden target, not a mark called "center".
public enum SideCallCopy {
    public static let headline = "Is the target left or right of the needle?"
    public static let leftButton = "Left of the needle"
    public static let rightButton = "Right of the needle"
    public static let leftHint = "The hidden target is left of the needle."
    public static let rightHint = "The hidden target is right of the needle."

    public static func subline(team: String, leftWord: String) -> String {
        "\(team) decides. Left means toward \(leftWord)."
    }
}
