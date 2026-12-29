//
//  HammerFeedbackPlayer.swift
//  Hammer + Nail
//
//  Procedural wood-strike / job-complete audio + tactile haptics.
//  AVAudioSession category `.ambient` mixes with Music / podcasts.
//

import AVFoundation
import UIKit

final class HammerFeedbackPlayer {
    static let shared = HammerFeedbackPlayer()

    private var strikePlayer: AVAudioPlayer?
    private var completePlayer: AVAudioPlayer?
    private var sessionConfigured = false

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let successNotify = UINotificationFeedbackGenerator()

    private init() {}

    func prepare() {
        if DemoScreenshotSeed.isEnabled { return }
        configureSessionIfNeeded()
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        successNotify.prepare()
        if strikePlayer == nil {
            strikePlayer = makePlayer(data: Self.synthesizeStrikeWAV())
        }
        if completePlayer == nil {
            completePlayer = makePlayer(data: Self.synthesizeCompleteWAV())
        }
    }

    func playHit(perfect: Bool = false) {
        if PlayerFeedbackPreferences.isSoundEnabled {
            configureSessionIfNeeded()
            strikePlayer?.currentTime = 0
            strikePlayer?.play()
        }
        guard PlayerFeedbackPreferences.isHapticsEnabled else { return }
        if perfect {
            heavyImpact.impactOccurred(intensity: 1.0)
        } else {
            lightImpact.impactOccurred(intensity: 0.9)
        }
    }

    func playNailSeated() {
        if PlayerFeedbackPreferences.isHapticsEnabled {
            mediumImpact.impactOccurred(intensity: 1.0)
        }
    }

    func playJobComplete() {
        if PlayerFeedbackPreferences.isSoundEnabled {
            configureSessionIfNeeded()
            completePlayer?.currentTime = 0
            completePlayer?.play()
        }
        if PlayerFeedbackPreferences.isHapticsEnabled {
            successNotify.notificationOccurred(.success)
        }
    }

    /// Celebration toast feedback — intensity scales knock + haptic. Honors Sound & Haptics toggles.
    func playCelebration(intensity: CelebrationIntensity) {
        switch intensity {
        case .minor:
            if PlayerFeedbackPreferences.isHapticsEnabled {
                lightImpact.impactOccurred(intensity: 0.85)
            }
        case .medium:
            playJobComplete()
        case .major:
            if PlayerFeedbackPreferences.isSoundEnabled {
                configureSessionIfNeeded()
                completePlayer?.currentTime = 0
                completePlayer?.play()
            }
            if PlayerFeedbackPreferences.isHapticsEnabled {
                heavyImpact.impactOccurred(intensity: 1.0)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                    self?.successNotify.notificationOccurred(.success)
                }
            }
        }
    }

    // MARK: - Session / players

    private func configureSessionIfNeeded() {
        guard !sessionConfigured else { return }
        if DemoScreenshotSeed.isEnabled { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])
            sessionConfigured = true
        } catch {
            print("HammerFeedbackPlayer: AVAudioSession setup failed: \(error)")
        }
    }

    private func makePlayer(data: Data) -> AVAudioPlayer? {
        do {
            let player = try AVAudioPlayer(data: data)
            player.prepareToPlay()
            player.volume = 0.85
            return player
        } catch {
            print("HammerFeedbackPlayer: player create failed: \(error)")
            return nil
        }
    }

    // MARK: - Lightweight procedural WAV (no bundled assets / no paid deps)

    /// Short woody “tick” — noise burst with a low thump.
    static func synthesizeStrikeWAV(sampleRate: Int = 22_050) -> Data {
        let duration = 0.09
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)
        var rng = SeededRNG(seed: 0x4841_4D4D_4552) // "HAMMER"
        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let env = exp(-t * 38)
            let thump = sin(2 * Double.pi * 110 * t) * 0.55
            let tick = sin(2 * Double.pi * 920 * t) * 0.22
            let noise = (rng.nextDouble() * 2 - 1) * 0.35
            let value = (thump + tick + noise) * env
            samples[i] = Int16(max(-1, min(1, value)) * Double(Int16.max - 1))
        }
        return pcm16WAV(samples: samples, sampleRate: sampleRate)
    }

    /// Heavier “seat / job done” knock with a brief rising chirp.
    static func synthesizeCompleteWAV(sampleRate: Int = 22_050) -> Data {
        let duration = 0.22
        let count = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let env = exp(-t * 14)
            let knock = sin(2 * Double.pi * 85 * t) * 0.7
            let body = sin(2 * Double.pi * 180 * t) * 0.35
            let sparkle = sin(2 * Double.pi * (480 + t * 600) * t) * 0.18 * exp(-t * 20)
            let value = (knock + body + sparkle) * env
            samples[i] = Int16(max(-1, min(1, value)) * Double(Int16.max - 1))
        }
        return pcm16WAV(samples: samples, sampleRate: sampleRate)
    }

    private static func pcm16WAV(samples: [Int16], sampleRate: Int) -> Data {
        let dataSize = samples.count * 2
        var data = Data()
        data.reserveCapacity(44 + dataSize)

        func appendASCII(_ string: String) {
            data.append(contentsOf: string.utf8)
        }
        func appendUInt16(_ value: UInt16) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt32(_ value: UInt32) {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendUInt32(UInt32(36 + dataSize))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32(16) // PCM chunk size
        appendUInt16(1) // PCM
        appendUInt16(1) // mono
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 2)) // byte rate
        appendUInt16(2) // block align
        appendUInt16(16) // bits
        appendASCII("data")
        appendUInt32(UInt32(dataSize))
        for sample in samples {
            var le = sample.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        return data
    }
}

/// Tiny deterministic RNG for stable procedural noise.
private struct SeededRNG {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0xDEAD_BEEF : seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1
        return state
    }

    mutating func nextDouble() -> Double {
        Double(next() % 10_000) / 10_000.0
    }
}

