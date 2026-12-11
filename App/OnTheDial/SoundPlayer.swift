import AVFoundation
import Foundation
import OnTheDialCore

@MainActor
final class SoundPlayer {
    private var players: [String: AVAudioPlayer] = [:]
    private var fireworkPool: [AVAudioPlayer] = []
    private var fireworkCursor = 0
    private var lastTick = Date.distantPast
    private var token = 0
    var muted = false

    func preload() {
        for name in ["tick", "whoosh", "chime", "miss", "score", "score3", "bullseye", "win"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { continue }
            guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            players[name] = player
        }
        fireworkPool.removeAll()
        if let url = Bundle.main.url(forResource: "firework", withExtension: "wav") {
            for _ in 0..<3 {
                guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
                player.prepareToPlay()
                fireworkPool.append(player)
            }
        }
    }

    func play(_ name: String) {
        guard !muted, let player = players[name] else { return }
        player.currentTime = 0
        player.play()
    }

    func playFirework() {
        guard !muted, !fireworkPool.isEmpty else { return }
        let player = fireworkPool[fireworkCursor % fireworkPool.count]
        fireworkCursor += 1
        player.currentTime = 0
        player.play()
    }

    func playTick() {
        guard !muted, let player = players["tick"] else { return }
        if player.isPlaying { return }
        let now = Date()
        guard now.timeIntervalSince(lastTick) >= 1.0 / 18.0 else { return }
        lastTick = now
        player.currentTime = 0
        player.play()
    }

    func playReveal(activePoints: Int, opponentPoints _: Int, win: Bool) {
        token += 1
        let mine = token
        play("whoosh")
        if activePoints == 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + RevealCue.miss) { [weak self] in
                guard let self, self.token == mine else { return }
                self.play("miss")
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + RevealCue.chime) { [weak self] in
                guard let self, self.token == mine else { return }
                self.play("chime")
            }
            let cue: String = switch activePoints {
            case 4...: "bullseye"
            case 3: "score3"
            default: "score"
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + RevealCue.result) { [weak self] in
                guard let self, self.token == mine else { return }
                self.play(cue)
            }
        }
        guard win else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + RevealCue.win) { [weak self] in
            guard let self, self.token == mine else { return }
            self.play("win")
        }
        for offset in RevealCue.fireworks {
            DispatchQueue.main.asyncAfter(deadline: .now() + offset) { [weak self] in
                guard let self, self.token == mine else { return }
                self.playFirework()
            }
        }
    }

    func cancelPending() {
        token += 1
        for name in ["whoosh", "chime", "miss", "score", "score3", "bullseye", "win"] {
            players[name]?.stop()
        }
        for player in fireworkPool {
            player.stop()
        }
    }
}
