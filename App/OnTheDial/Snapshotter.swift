import AppKit
import OnTheDialCore
import SwiftUI

enum Snapshotter {
    @MainActor
    static func render(to directory: String) {
        let folder = URL(fileURLWithPath: directory, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let cards = ((try? BundledCards.family()) ?? []).prefix(40)
        let deck = cards.isEmpty
            ? [SpectrumCard(id: "x", left: "Quiet room", right: "Parade")]
            : Array(cards)

        func fresh() -> GameEngine {
            GameEngine(cards: deck, seed: 42, firstTeam: .amber, winTarget: 6, names: [.amber: "Comets", .violet: "Meteors"])
        }

        func host(_ engine: GameEngine, howTo: Bool = false, history: Bool = false) -> some View {
            let model = GameModel(engine: engine, persist: false, reduceMotion: true)
            model.showHowTo = howTo
            model.showHistory = history
            return RootView()
                .environmentObject(model)
                .frame(width: 1200, height: 800)
        }

        var setup = fresh()
        save(host(setup), "setup", folder)

        var look = fresh()
        try? look.startGame()
        save(host(look), "look-away", folder)

        var peek = fresh()
        try? peek.startGame()
        try? peek.showTarget()
        try? peek.setClue("Tuesday soup")
        save(host(peek), "psychic-reveal", folder)

        var guess = peek
        try? guess.hideTarget()
        try? guess.setNeedle(0.62)
        save(host(guess), "team-guessing", folder)

        var call = guess
        try? call.lockIn()
        save(host(call), "opponent-call", folder)

        var reveal = call
        try? reveal.call(.left)
        save(host(reveal), "reveal-score", folder)

        save(HistoryView(entries: reveal.state.history, names: reveal.state.teamNames, close: {}), "history", folder)
        save(HowToView(close: {}), "how-to", folder)

        var win = fresh()
        try? win.setWinTarget(4)
        try? win.startGame()
        if win.state.phase == .lookAway {
            try? win.showTarget()
            try? win.hideTarget()
            if let center = win.state.round?.layout.center {
                try? win.setNeedle(center)
            }
            try? win.lockIn()
            try? win.call(.left)
        }
        save(host(win), "win", folder)
    }

    @MainActor
    private static func save<V: View>(_ view: V, _ name: String, _ folder: URL) {
        for scheme in [ColorScheme.light, ColorScheme.dark] {
            let labeled = scheme == .dark ? "dark" : "light"
            let content = view
                .frame(width: 1200, height: 800)
                .preferredColorScheme(scheme)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            renderer.isOpaque = true
            guard let image = renderer.nsImage,
                  let tiff = image.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else { continue }
            let url = folder.appendingPathComponent("\(labeled)-\(name).png")
            try? png.write(to: url)
        }
    }
}
