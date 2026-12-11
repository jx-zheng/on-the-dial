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
/// band is the narrowest, then the 3s, then the outer 2s. The centre may sit
/// on either rim. Bands that fall off the dial stay in `edges` for scoring
/// and are clipped only when drawn.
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

    /// The part of each band that lies on the dial. A band that falls entirely
    /// past a rim is omitted. Scoring still uses the unclipped edges.
    public var visibleBands: [Band] {
        bands.compactMap { band in
            let lower = min(1, max(0, band.lower))
            let upper = min(1, max(0, band.upper))
            guard upper - lower > 1e-8 else { return nil }
            return Band(points: band.points, lower: lower, upper: upper)
        }
    }

    /// A needle on a shared edge scores the better of the two bands.
    /// Outer edges score 2 rather than a miss. There is no wrap past either rim.
    public func points(at needle: Double) -> Int {
        if !needle.isFinite { return 0 }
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

    /// Places the fan on `requested` without pulling it back inside the dial.
    /// A centre of 0 or 1 sits on a rim: the 4 band reaches that rim, and the
    /// outer bands hang off it. Values outside 0...1 clamp to the rims.
    /// A non-finite request becomes the middle of the dial.
    public static func layout(center requested: Double) -> TargetLayout {
        let requestedFinite = requested.isFinite ? requested : 0.5
        let center = min(1, max(0, requestedFinite))
        let half = halfWidth
        var e0 = center - half
        let e1 = e0 + width2
        let e2 = e1 + width3
        let e3 = e2 + width4
        let e4 = e3 + width3
        var e5 = e4 + width2
        if abs(e0) < 1e-12 { e0 = 0 }
        if abs(e5 - 1) < 1e-12 { e5 = 1 }
        let resolved = (e2 + e3) / 2
        return TargetLayout(center: resolved, edges: [e0, e1, e2, e3, e4, e5])
    }

    /// Maps a unit draw onto the closed dial. 0 and 1 are the two rims.
    public static func randomCenter(unit: Double) -> Double {
        if !unit.isFinite || unit <= 0 { return 0 }
        if unit >= 1 { return 1 }
        return unit
    }

    /// Uniform on the closed dial, including both rims.
    /// `SeededRNG.nextUnit()` is half-open `[0, 1)`. Scaling by
    /// `2^53 / (2^53 - 1)` sends that generator's maximum onto 1, so a draw
    /// of 0 and a draw of the maximum are the two extremes.
    public static func randomCenter(using rng: inout some DialRandomSource) -> Double {
        let steps = 9007199254740992.0
        let unit = rng.nextUnit() * steps / (steps - 1)
        return randomCenter(unit: unit)
    }
}

/// Anything that can draw the unit value used to place a target.
public protocol DialRandomSource {
    mutating func nextUnit() -> Double
}

extension SeededRNG: DialRandomSource {}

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

/// Maps macOS scrollWheel vertical deltas to dial movement (0...1).
/// Physical two-finger swipe UP always moves clockwise (+); DOWN always moves counterclockwise (-).
public enum DialSwipe {
    public static let precisePointsPerFullSweep: Double = 520.0
    public static let momentumDamping: Double = 0.65
    public static let notchedDegreesPerUnit: Double = 3.0

    public static func delta(
        scrollingDeltaY: Double,
        inverted: Bool,
        precise: Bool,
        isMomentum: Bool
    ) -> Double {
        guard scrollingDeltaY.isFinite, abs(scrollingDeltaY) > 1e-6 else { return 0 }
        let fingerUp = inverted ? -scrollingDeltaY : scrollingDeltaY
        if precise {
            let raw = fingerUp / precisePointsPerFullSweep
            return isMomentum ? raw * momentumDamping : raw
        }
        return fingerUp * (notchedDegreesPerUnit / 180.0)
    }
}
