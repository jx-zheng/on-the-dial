import XCTest
@testable import OnTheDialCore

final class SoundTests: XCTestCase {
    func testBundledSoundsStaySoftShortAndUnclipped() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let folder = root.appendingPathComponent("App/Resources/Sounds")
        let names = ["tick", "whoosh", "chime", "miss", "score", "score3", "bullseye", "win", "firework"]
        for name in names {
            let url = folder.appendingPathComponent("\(name).wav")
            let sound = try WavFile(url: url)
            let peak = sound.peak
            let rms = sound.rms
            print(String(format: "SOUND %@ peak=%.5f rms=%.5f duration=%.3fs", name, peak, rms, sound.duration))
            XCTAssertLessThanOrEqual(sound.duration, 0.60, name)
            XCTAssertLessThanOrEqual(peak, 0.25, name)
            XCTAssertFalse(sound.clipped, "\(name) has a full-scale sample")
        }
    }

    func testRevealCuesDoNotStackPastThePeak() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let folder = root.appendingPathComponent("App/Resources/Sounds")
        func load(_ name: String) throws -> [Double] {
            try WavFile(url: folder.appendingPathComponent("\(name).wav")).samples
        }
        let whoosh = try load("whoosh")
        let chime = try load("chime")
        let missSound = try load("miss")
        let score = try load("score")
        let score3 = try load("score3")
        let bullseye = try load("bullseye")
        let win = try load("win")
        let firework = try load("firework")

        func offset(_ seconds: Double) -> Int { Int((seconds * 44100).rounded()) }
        func peak(_ parts: [(Int, [Double])]) -> Double {
            var length = 0
            for (start, samples) in parts {
                length = max(length, start + samples.count)
            }
            var sum = [Double](repeating: 0, count: length)
            for (start, samples) in parts {
                for (index, sample) in samples.enumerated() {
                    sum[start + index] += sample
                }
            }
            return sum.map { abs($0) }.max() ?? 0
        }

        let miss = peak([
            (offset(RevealCue.whoosh), whoosh),
            (offset(RevealCue.miss), missSound)
        ])
        let score2Peak = peak([
            (offset(RevealCue.whoosh), whoosh),
            (offset(RevealCue.chime), chime),
            (offset(RevealCue.result), score)
        ])
        let score3Peak = peak([
            (offset(RevealCue.whoosh), whoosh),
            (offset(RevealCue.chime), chime),
            (offset(RevealCue.result), score3)
        ])
        var winParts: [(Int, [Double])] = [
            (offset(RevealCue.whoosh), whoosh),
            (offset(RevealCue.chime), chime),
            (offset(RevealCue.result), bullseye),
            (offset(RevealCue.win), win)
        ]
        for fwOffset in RevealCue.fireworks {
            winParts.append((offset(fwOffset), firework))
        }
        let hit = peak(winParts)
        print(String(format: "REVEAL miss=%.5f score2=%.5f score3=%.5f hit=%.5f", miss, score2Peak, score3Peak, hit))
        XCTAssertLessThanOrEqual(miss, 0.30)
        XCTAssertLessThanOrEqual(score2Peak, 0.30)
        XCTAssertLessThanOrEqual(score3Peak, 0.30)
        XCTAssertLessThanOrEqual(hit, 0.30)
    }
}

private struct WavFile {
    var samples: [Double]

    var duration: Double { Double(samples.count) / 44100.0 }
    var peak: Double { samples.map(abs).max() ?? 0 }
    var rms: Double {
        guard !samples.isEmpty else { return 0 }
        let energy = samples.reduce(0.0) { $0 + $1 * $1 }
        return (energy / Double(samples.count)).squareRoot()
    }
    var clipped: Bool { samples.contains { abs($0) >= 32767.0 / 32768.0 } }

    init(url: URL) throws {
        let data = try Data(contentsOf: url)
        guard data.count > 44, data.prefix(4) == Data("RIFF".utf8) else {
            throw NSError(domain: "wav", code: 1)
        }
        var offset = 12
        var pcm = Data()
        while offset + 8 <= data.count {
            let chunk = data.subdata(in: offset..<offset + 4)
            let size = Int(UInt32(data[offset + 4])
                | (UInt32(data[offset + 5]) << 8)
                | (UInt32(data[offset + 6]) << 16)
                | (UInt32(data[offset + 7]) << 24))
            let start = offset + 8
            let end = min(data.count, start + size)
            if chunk == Data("data".utf8) {
                pcm = data.subdata(in: start..<end)
                break
            }
            offset = start + size + (size % 2)
        }
        var values: [Double] = []
        values.reserveCapacity(pcm.count / 2)
        var index = 0
        while index + 1 < pcm.count {
            let raw = Int16(bitPattern: UInt16(pcm[index]) | (UInt16(pcm[index + 1]) << 8))
            values.append(Double(raw) / 32768.0)
            index += 2
        }
        samples = values
    }
}
