import Combine
import CoreVideo
import Foundation

/// Needle physics. A display link runs only while the needle is still moving.
@MainActor
final class DialModel: ObservableObject {
    @Published private(set) var position: Double = 0.5
    @Published private(set) var animating = false

    var onTick: (() -> Void)?
    var reduceMotion = false

    private var velocity: Double = 0
    private var lastSampleTime: TimeInterval = 0
    private var lastTick: TimeInterval = 0
    private var lastDetent: Int = 90
    private var settleElapsed: Double = 0
    private var displayLink: CVDisplayLink?
    private var linkBox: LinkBox?
    private let stepSize = 1.0 / 180.0
    /// One tick each time the drag crosses this many degree marks.
    private let tickEveryDegrees = 4

    func setImmediate(_ value: Double) {
        stop()
        position = clamp(value)
        lastDetent = detent(position)
        velocity = 0
    }

    func grab(_ value: Double, at time: TimeInterval) {
        stop()
        let next = clamp(value)
        if lastSampleTime > 0 {
            let dt = time - lastSampleTime
            if dt > 0.004, dt < 0.12 {
                velocity = (next - position) / dt
            }
        }
        noteDetents(from: position, to: next)
        position = next
        lastSampleTime = time
    }

    func release() {
        lastSampleTime = 0
        if reduceMotion || abs(velocity) < 0.02 {
            let snapped = snap(position)
            noteDetents(from: position, to: snapped)
            position = snapped
            velocity = 0
            return
        }
        velocity = min(1.6, max(-1.6, velocity))
        settleElapsed = 0
        startLink()
    }

    func nudge(steps: Int) {
        stop()
        let next = clamp(position + Double(steps) * stepSize)
        position = next
        lastDetent = detent(position)
        velocity = 0
        onTick?()
    }

    func scrollBy(_ delta: Double) {
        if displayLink != nil || animating {
            stop()
        }
        let next = clamp(position + delta)
        guard next != position else { return }
        noteDetents(from: position, to: next)
        position = next
    }

    func finishScroll() {
        let target = clamp(snap(position))
        if reduceMotion || abs(target - position) <= 0.0006 {
            noteDetents(from: position, to: target)
            position = target
            stop()
            return
        }
        settleElapsed = 0
        velocity = 0
        startLink()
    }

    func stop() {
        if let displayLink {
            CVDisplayLinkStop(displayLink)
        }
        displayLink = nil
        linkBox = nil
        animating = false
        velocity = 0
        settleElapsed = 0
        lastTick = 0
    }

    fileprivate func step(timestamp: TimeInterval) {
        let dt: Double
        if lastTick == 0 {
            dt = 1.0 / 120.0
        } else {
            dt = min(1.0 / 30.0, max(1.0 / 240.0, timestamp - lastTick))
        }
        lastTick = timestamp
        settleElapsed += dt
        velocity *= exp(-3.4 * dt)
        var next = position + velocity * dt
        if next <= 0 { next = 0; velocity = 0 }
        if next >= 1 { next = 1; velocity = 0 }
        if abs(velocity) < 0.18 {
            let target = snap(next)
            let delta = target - next
            velocity += (86 * delta - 15 * velocity) * dt
            next += velocity * dt
            if abs(next - target) < 0.0006, abs(velocity) < 0.025 {
                noteDetents(from: position, to: target)
                position = clamp(target)
                stop()
                return
            }
        }
        if settleElapsed > 1.4 {
            let target = snap(next)
            noteDetents(from: position, to: target)
            position = clamp(target)
            stop()
            return
        }
        next = clamp(next)
        noteDetents(from: position, to: next)
        position = next
    }

    private func startLink() {
        guard displayLink == nil else { return }
        animating = true
        let box = LinkBox()
        box.owner = self
        linkBox = box
        var link: CVDisplayLink?
        guard CVDisplayLinkCreateWithActiveCGDisplays(&link) == kCVReturnSuccess, let link else {
            animating = false
            return
        }
        let pointer = Unmanaged.passUnretained(box).toOpaque()
        CVDisplayLinkSetOutputCallback(link, { _, _, _, _, _, userInfo -> CVReturn in
            guard let userInfo else { return kCVReturnSuccess }
            let box = Unmanaged<LinkBox>.fromOpaque(userInfo).takeUnretainedValue()
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    box.owner?.step(timestamp: Date().timeIntervalSinceReferenceDate)
                }
            }
            return kCVReturnSuccess
        }, pointer)
        CVDisplayLinkStart(link)
        displayLink = link
    }

    private func snap(_ value: Double) -> Double {
        clamp((value / stepSize).rounded() * stepSize)
    }

    private func detent(_ value: Double) -> Int {
        Int((value / stepSize).rounded())
    }

    private func noteDetents(from _: Double, to new: Double) {
        let next = detent(new)
        if abs(next - lastDetent) >= tickEveryDegrees {
            onTick?()
            lastDetent = next
        }
    }

    private func clamp(_ value: Double) -> Double { min(1, max(0, value)) }

    var voiceValue: String {
        let phrase: String
        if position < 0.34 {
            phrase = "Toward the left end"
        } else if position > 0.66 {
            phrase = "Toward the right end"
        } else {
            phrase = "Near the middle"
        }
        return String(format: "needle=%.4f; %@", position, phrase)
    }
}

private final class LinkBox {
    weak var owner: DialModel?
}
