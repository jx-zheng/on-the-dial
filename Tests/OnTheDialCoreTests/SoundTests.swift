import XCTest

final class SoundTests: XCTestCase {
    func testBundledSoundsStaySoftShortAndUnclipped() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let folder = root.appendingPathComponent("App/Resources/Sounds")
        let names = ["tick", "whoosh", "chime", "score", "bullseye", "win"]
        for name in names {
            let url = folder.appendingPathComponent("\(name).wav")
            let sound = try WavFile(url: url)
            let peak = sound.peak
            let rms = sound.rms
            print(String(format: "SOUND %@ peak=%.5f rms=%.5f duration=%.3fs", name, peak, rms, sound.duration))
            XCTAssertLessThanOrEqual(sound.duration, 0.250, name)
            XCTAssertLessThanOrEqual(peak, 0.07, name)
            XCTAssertFalse(sound.clipped, "\(name) has a full-scale sample")
        }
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
