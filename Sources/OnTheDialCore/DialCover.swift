import Foundation

/// Opaque face that sits on the target fan whenever the table should not see it.
/// There is no alpha. A sampled pixel is either this colour or a band fill.
public enum DialCover {
    public static let opacity: Double = 1
    public static let light = BandInk.RGB(r: 0.93, g: 0.90, b: 0.86)
    public static let dark = BandInk.RGB(r: 0.10, g: 0.11, b: 0.14)

    public static func color(dark schemeIsDark: Bool) -> BandInk.RGB {
        schemeIsDark ? Self.dark : light
    }

    /// The left-right glyph between the two ends. It is not the needle.
    /// The side call omits it so the only pointer on the dial is the locked needle.
    public static func showsAxisArrow(in phase: Phase) -> Bool {
        phase != .opponentCall
    }

    /// The clue giver's turn hides the needle so the target fan is read without a pointer.
    public static func showsNeedle(in phase: Phase) -> Bool {
        switch phase {
        case .lookAway, .psychicPeek:
            return false
        case .setup, .teamGuess, .opponentCall, .reveal, .gameOver:
            return true
        }
    }

    /// The clue giver's peek, the reveal, and the win show the fan.
    /// Every other round phase paints the target zone with the cover.
    public static func hidesTarget(in phase: Phase) -> Bool {
        switch phase {
        case .lookAway, .teamGuess, .opponentCall:
            return true
        case .setup, .psychicPeek, .reveal, .gameOver:
            return false
        }
    }

    /// Samples along the target fan. Hidden phases return the cover colour on every sample.
    public static func targetZonePixels(
        layout: TargetLayout,
        phase: Phase,
        dark: Bool,
        samples: Int = 32
    ) -> [BandInk.RGB] {
        let cover = color(dark: dark)
        let hidden = hidesTarget(in: phase)
        let start = min(1, max(0, layout.edges[0]))
        let end = min(1, max(0, layout.edges[layout.edges.count - 1]))
        let count = max(1, samples)
        return (0..<count).map { index in
            let t = start + (end - start) * (Double(index) + 0.5) / Double(count)
            if hidden { return cover }
            let points = layout.points(at: t)
            if points == 0 { return cover }
            return BandInk.fill(for: points)
        }
    }
}
