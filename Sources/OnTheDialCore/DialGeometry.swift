import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

public struct Band: Equatable, Codable, Sendable {
    public let points: Int
    public let lower: Double
    public let upper: Double

    public init(points: Int, lower: Double, upper: Double) {
        self.points = points
        self.lower = lower
        self.upper = upper
    }
}

/// Five scoring bands, left to right: 2, 3, 4, 3, 2.
/// Widths are fractions of the semicircle (1.0 is the full dial). The centre
/// band is the narrowest, then the 3s, then the outer 2s. The whole fan is
/// placed so it sits fully inside the dial.
public struct TargetLayout: Equatable, Codable, Sendable {
    public let center: Double
    /// Six edges from the left rim of the fan to the right rim.
    public let edges: [Double]

    public init(center: Double, edges: [Double]) {
        self.center = center
        self.edges = edges
    }

    public var bands: [Band] {
        let points = [2, 3, 4, 3, 2]
        return (0..<5).map { index in
            Band(points: points[index], lower: edges[index], upper: edges[index + 1])
        }
    }

    /// A needle on a shared edge scores the better of the two bands.
    /// Outer edges score 2 rather than a miss.
    public func points(at needle: Double) -> Int {
        let e0 = edges[0]
        let e1 = edges[1]
        let e2 = edges[2]
        let e3 = edges[3]
        let e4 = edges[4]
        let e5 = edges[5]
        if needle < e0 || needle > e5 { return 0 }
        if needle < e1 { return 2 }
        if needle < e2 { return 3 }
        if needle <= e3 { return 4 }
        if needle <= e4 { return 3 }
        return 2
    }
}

public enum DialProportions {
    public static let width2: Double = 18.0 / 180.0
    public static let width3: Double = 14.0 / 180.0
    public static let width4: Double = 10.0 / 180.0

    public static var totalWidth: Double { width2 * 2 + width3 * 2 + width4 }
    public static var halfWidth: Double { width2 + width3 + width4 / 2 }

    public static func layout(center requested: Double) -> TargetLayout {
        let half = halfWidth
        let clamped = min(max(requested, half), 1 - half)
        var e0 = clamped - half
        if abs(e0) < 1e-9 { e0 = 0 }
        if e0 < 0 { e0 = 0 }
        let e1 = e0 + width2
        let e2 = e1 + width3
        let e3 = e2 + width4
        let e4 = e3 + width3
        var e5 = e4 + width2
        if abs(e5 - 1) < 1e-9 { e5 = 1 }
        if e5 > 1 { e5 = 1 }
        let center = (e2 + e3) / 2
        return TargetLayout(center: center, edges: [e0, e1, e2, e3, e4, e5])
    }

    public static func randomCenter(using rng: inout SeededRNG) -> Double {
        let half = halfWidth
        return half + rng.nextUnit() * (1 - 2 * half)
    }
}

public enum Side: String, Codable, Equatable, Sendable, CaseIterable {
    case left
    case right

    public var other: Side { self == .left ? .right : .left }
}

public struct RoundPoints: Equatable, Codable, Sendable {
    public let active: Int
    public let opponent: Int
    public let correctSide: Side?

    public init(active: Int, opponent: Int, correctSide: Side?) {
        self.active = active
        self.opponent = opponent
        self.correctSide = correctSide
    }
}

public enum Scoring {
    /// Centre left of the needle means the correct call is left.
    public static func correctSide(needle: Double, center: Double) -> Side? {
        if needle < center { return .right }
        if needle > center { return .left }
        return nil
    }

    public static func evaluate(needle: Double, layout: TargetLayout, call: Side) -> RoundPoints {
        let active = layout.points(at: needle)
        let side = correctSide(needle: needle, center: layout.center)
        let opponent: Int
        if active == 4 {
            opponent = 0
        } else if let side, side == call {
            opponent = 1
        } else {
            opponent = 0
        }
        return RoundPoints(active: active, opponent: opponent, correctSide: side)
    }
}

/// Pixel layout shared by the Mac dial and the UI test, so a drag aimed at a
/// position lands on that position. Position 0 is the left end, 1 is the right.
public enum DialLayout {
    public static let sideMargin: Double = 18
    public static let bottomInset: Double = 16
    public static let topMargin: Double = 12

    public static func radius(width: Double, height: Double) -> Double {
        min(width / 2 - sideMargin, height - bottomInset - topMargin)
    }

    public static func pivot(width: Double, height: Double) -> (x: Double, y: Double) {
        (width / 2, height - bottomInset)
    }

    public static func point(position: Double, width: Double, height: Double) -> (x: Double, y: Double) {
        let c = pivot(width: width, height: height)
        let r = radius(width: width, height: height)
        let t = min(1, max(0, position))
        let angle = Double.pi * (1 - t)
        return (c.x + cos(angle) * r, c.y - sin(angle) * r)
    }

    public static func position(x: Double, y: Double, width: Double, height: Double) -> Double {
        let c = pivot(width: width, height: height)
        let dx = x - c.x
        let dy = c.y - y
        if dy <= 0 {
            return dx >= 0 ? 1 : 0
        }
        var angle = atan2(dy, dx)
        if angle < 0 { angle = 0 }
        if angle > Double.pi { angle = Double.pi }
        let t = 1 - angle / Double.pi
        return min(1, max(0, t))
    }
}
