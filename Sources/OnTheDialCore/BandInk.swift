import Foundation

/// Ink for the 2 / 3 / 4 labels that sit on the scoring bands.
/// The fills match the colors drawn on the dial. The chosen ink is the one
/// with the higher contrast, and it has to clear WCAG AA body text (4.5:1).
public enum BandInk {
    public struct RGB: Equatable, Sendable {
        public var r: Double
        public var g: Double
        public var b: Double

        public init(r: Double, g: Double, b: Double) {
            self.r = r
            self.g = g
            self.b = b
        }
    }

    public static let fill2 = RGB(r: 0.73, g: 0.38, b: 0.30)
    public static let fill3 = RGB(r: 0.16, g: 0.58, b: 0.54)
    public static let fill4 = RGB(r: 0.93, g: 0.74, b: 0.22)
    public static let black = RGB(r: 0, g: 0, b: 0)
    public static let white = RGB(r: 1, g: 1, b: 1)

    public static func fill(for points: Int) -> RGB {
        switch points {
        case 4: return fill4
        case 3: return fill3
        default: return fill2
        }
    }

    public static func ink(for points: Int) -> RGB {
        let band = fill(for: points)
        let onWhite = contrast(white, band)
        let onBlack = contrast(black, band)
        return onBlack >= onWhite ? black : white
    }

    public static func contrast(_ a: RGB, _ b: RGB) -> Double {
        let left = luminance(a)
        let right = luminance(b)
        let lighter = max(left, right)
        let darker = min(left, right)
        return (lighter + 0.05) / (darker + 0.05)
    }

    public static func luminance(_ color: RGB) -> Double {
        func channel(_ value: Double) -> Double {
            if value <= 0.04045 {
                return value / 12.92
            }
            return pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b)
    }
}
