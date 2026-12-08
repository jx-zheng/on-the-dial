import AVFoundation
import Foundation
import OnTheDialCore

@MainActor
final class SoundPlayer {
    private var players: [String: AVAudioPlayer] = [:]
    private var lastTick = Date.distantPast
    private var token = 0
    var muted = false

    func preload() {
        for name in ["tick", "whoosh", "chime", "score", "bullseye", "win"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { continue }
            guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            players[name] = player
        }
    }

    func play(_ name: String) {
        guard !muted, let player = players[name] else { return }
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

    func playReveal(bullseye: Bool, win: Bool) {
        token += 1
        let mine = token
        play("whoosh")
        DispatchQueue.main.asyncAfter(deadline: .now() + RevealCue.chime) { [weak self] in
            guard let self, self.token == mine else { return }
            self.play("chime")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + RevealCue.result) { [weak self] in
            guard let self, self.token == mine else { return }
            self.play(bullseye ? "bullseye" : "score")
        }
        guard win else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + RevealCue.win) { [weak self] in
            guard let self, self.token == mine else { return }
            self.play("win")
        }
    }

    func cancelPending() {
        token += 1
    }
}
