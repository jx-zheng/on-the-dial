import Foundation

/// Deterministic splitmix64 stream. The same seed yields the same draws on
/// every platform because uniform values are produced here, not by the
/// standard library.
public struct SeededRNG: RandomNumberGenerator, Codable, Equatable, Sendable {
    public var state: UInt64

    public init(seed: UInt64) {
        var x = seed &+ 0x9E3779B97F4A7C15
        x = (x ^ (x >> 30)) &* 0xBF58476D1CE4E5B9
        x = (x ^ (x >> 27)) &* 0x94D049BB133111EB
        x = x ^ (x >> 31)
        self.state = x == 0 ? 0xA5A5A5A5A5A5A5A5 : x
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// Uniform in `[0, 1)`.
    public mutating func nextUnit() -> Double {
        let bits = next() >> 11
        return Double(bits) / 9007199254740992.0
    }

    public mutating func int(below upper: Int) -> Int {
        precondition(upper > 0)
        if upper == 1 { return 0 }
        let limit = UInt64(upper)
        let zone = UInt64.max - (UInt64.max % limit)
        while true {
            let roll = next()
            if roll < zone {
                return Int(roll % limit)
            }
        }
    }
}
