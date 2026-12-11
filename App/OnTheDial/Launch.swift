import Foundation
import OnTheDialCore

struct LaunchConfig {
    var seed: UInt64?
    var appearance: String?
    var winTarget: Int?
    #if DEBUG || DEMO
    var uitest = false
    var demo = false
    #endif
    var reduceMotion = false
    var selfTest = false
    var snapshotDir: String?

    static func parse(_ args: [String] = CommandLine.arguments) -> LaunchConfig {
        var config = LaunchConfig()
        var index = 1
        while index < args.count {
            let arg = args[index]
            func take() -> String? {
                guard index + 1 < args.count else { return nil }
                index += 1
                return args[index]
            }
            switch arg {
            case "--selftest":
                config.selfTest = true
            #if DEBUG || DEMO
            case "--uitest":
                config.uitest = true
            case "--demo":
                config.demo = true
            #endif
            case "--reduce-motion":
                config.reduceMotion = true
            case "--seed":
                if let raw = take(), let value = UInt64(raw) { config.seed = value }
            case "--appearance":
                config.appearance = take()
            case "--win-target":
                if let raw = take(), let value = Int(raw) { config.winTarget = value }
            case "--snapshot":
                config.snapshotDir = take()
            default:
                break
            }
            index += 1
        }
        return config
    }
}

enum Runtime {
    static var config = LaunchConfig.parse()
}

struct SavedSession: Codable {
    var seed: UInt64
    var state: GameState
    var undoStack: [UndoMark]
    var mute: Bool
}

enum SessionStore {
    static func fileURL() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = base.appendingPathComponent("io.github.jx-zheng.onthedial", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("session.json")
    }

    static func load() -> SavedSession? {
        guard let url = try? fileURL(),
              let data = try? Data(contentsOf: url) else { return nil }
        guard let session = try? JSONDecoder().decode(SavedSession.self, from: data),
              session.state.isRestorable else { return nil }
        return session
    }

    static func save(_ session: SavedSession) {
        guard let url = try? fileURL(),
              let data = try? JSONEncoder().encode(session) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
