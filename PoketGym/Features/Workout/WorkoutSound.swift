import AVFoundation
import Foundation

/// The few sound effects of a workout, synthesized here so there are no audio files to ship:
/// a tick in the last seconds of a rest, a chime when it ends, a ratchet while a weight ruler turns,
/// a soft pop when a set is logged and a swish when an exercise card opens. They mix with whatever the user is playing and follow the
/// silent switch. One switch in Settings > 알림 turns them all off.
@MainActor
enum WorkoutSound {
    static let enabledKey = "soundEffectsEnabled"

    enum Effect: CaseIterable {
        case tick, chime, ratchet, pop, open
    }

    static func play(_ effect: Effect) {
        guard UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true else { return }
        prepareSession()
        let pool = pools[effect] ?? makePool(effect)
        let next = (cursor[effect] ?? 0) % pool.count
        cursor[effect] = next + 1
        let player = pool[next]
        player.currentTime = 0
        player.play()
    }

    private static var pools: [Effect: [AVAudioPlayer]] = [:]
    private static var cursor: [Effect: Int] = [:]
    private static var sessionReady = false

    private static func prepareSession() {
        guard !sessionReady else { return }
        sessionReady = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private static func makePool(_ effect: Effect) -> [AVAudioPlayer] {
        let data = wav(samples(for: effect))
        let count = effect == .ratchet ? 5 : 2
        let players = (0..<count).compactMap { _ -> AVAudioPlayer? in
            let player = try? AVAudioPlayer(data: data)
            player?.volume = volume(effect)
            player?.prepareToPlay()
            return player
        }
        pools[effect] = players
        return players
    }

    private static func volume(_ effect: Effect) -> Float {
        switch effect {
        case .tick: 0.5
        case .chime: 0.6
        case .ratchet: 0.35
        case .pop: 0.4
        case .open: 0.35
        }
    }

    private static let rate = 44_100.0

    /// A decaying sine: `freq` Hz for `seconds`, starting at `start`, mixed into `out`.
    private static func tone(_ out: inout [Float], freq: Double, start: Double = 0, seconds: Double, decay: Double, gain: Float = 1) {
        let first = Int(start * rate)
        let n = Int(seconds * rate)
        if out.count < first + n { out += [Float](repeating: 0, count: first + n - out.count) }
        for i in 0..<n {
            let t = Double(i) / rate
            let attack = min(t / 0.002, 1)
            out[first + i] += gain * Float(attack * exp(-t * decay) * sin(2 * .pi * freq * t))
        }
    }

    private static func samples(for effect: Effect) -> [Float] {
        var out: [Float] = []
        switch effect {
        case .tick:
            tone(&out, freq: 1800, seconds: 0.05, decay: 90)
            tone(&out, freq: 900, seconds: 0.05, decay: 90, gain: 0.4)
        case .chime:
            tone(&out, freq: 880, seconds: 0.45, decay: 7, gain: 0.7)
            tone(&out, freq: 1318.5, start: 0.16, seconds: 0.6, decay: 6, gain: 0.7)
        case .ratchet:
            // A short click on a low thump, like a pawl dropping onto a gear tooth.
            tone(&out, freq: 2400, seconds: 0.02, decay: 220, gain: 0.6)
            tone(&out, freq: 140, seconds: 0.03, decay: 140, gain: 0.8)
        case .open:
            // A soft rising two-note "swish": a card sliding open.
            tone(&out, freq: 420, seconds: 0.08, decay: 40, gain: 0.5)
            tone(&out, freq: 630, start: 0.04, seconds: 0.1, decay: 38, gain: 0.5)
        case .pop:
            tone(&out, freq: 520, seconds: 0.09, decay: 45, gain: 0.8)
            tone(&out, freq: 780, seconds: 0.07, decay: 55, gain: 0.3)
        }
        return out
    }

    /// 16-bit mono PCM in a WAV container.
    private static func wav(_ samples: [Float]) -> Data {
        var pcm = Data(capacity: samples.count * 2)
        for sample in samples {
            var v = Int16(max(min(sample, 1), -1) * Float(Int16.max) * 0.9).littleEndian
            withUnsafeBytes(of: &v) { pcm.append(contentsOf: $0) }
        }
        func le32(_ x: UInt32) -> Data { var v = x.littleEndian; return Data(bytes: &v, count: 4) }
        func le16(_ x: UInt16) -> Data { var v = x.littleEndian; return Data(bytes: &v, count: 2) }
        var data = Data("RIFF".utf8)
        data += le32(UInt32(36 + pcm.count))
        data += Data("WAVEfmt ".utf8)
        data += le32(16) + le16(1) + le16(1) + le32(UInt32(rate)) + le32(UInt32(rate) * 2) + le16(2) + le16(16)
        data += Data("data".utf8) + le32(UInt32(pcm.count)) + pcm
        return data
    }
}
