//
//  VoiceClient.swift
//  SuperFlowKeyboard
//
//  Keyboard side of the voice bridge: sends start/stop/cancel to the SuperFlow
//  app, reads its state/transcript from the App Group, and polls the mic level
//  for the waveform. (Needs "Allow Full Access" to reach the App Group.)
//

import Foundation

@MainActor
final class VoiceClient {
    private let defaults = VoiceShared.defaults
    private var observer: DarwinObserver?
    private var levelTimer: Timer?
    private var onLevel: ((Double) -> Void)?

    /// Called on the main actor whenever the app reports a change.
    var onStateChange: (() -> Void)?

    init() {
        observer = DarwinObserver(names: [VoiceShared.stateChanged]) { [weak self] _ in
            self?.onStateChange?()
        }
    }

    /// True while the app's background mic session is alive (fresh heartbeat).
    var isSessionAlive: Bool {
        guard let beat = defaults?.double(forKey: VoiceShared.Key.heartbeat), beat > 0 else { return false }
        return Date().timeIntervalSince1970 - beat < 3.5
    }

    var state: VoiceShared.State {
        VoiceShared.State(rawValue: defaults?.string(forKey: VoiceShared.Key.state) ?? "") ?? .idle
    }
    var eventID: Int { defaults?.integer(forKey: VoiceShared.Key.eventID) ?? 0 }
    var eventKind: String { defaults?.string(forKey: VoiceShared.Key.eventKind) ?? "" }
    var eventAge: TimeInterval {
        Date().timeIntervalSince1970 - (defaults?.double(forKey: VoiceShared.Key.eventTime) ?? 0)
    }
    var transcript: String { defaults?.string(forKey: VoiceShared.Key.transcript) ?? "" }
    var errorMessage: String { defaults?.string(forKey: VoiceShared.Key.error) ?? "" }

    /// Last event this keyboard already handled (shared, so a recreated keyboard
    /// never inserts the same transcript twice).
    var consumedID: Int {
        get { defaults?.integer(forKey: VoiceShared.Key.consumedID) ?? 0 }
        set { defaults?.set(newValue, forKey: VoiceShared.Key.consumedID) }
    }

    func send(_ command: String) {
        VoiceShared.post(command)
    }

    func startLevelPolling(_ handler: @escaping (Double) -> Void) {
        onLevel = handler
        guard levelTimer == nil else { return }
        levelTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pollLevel() }
        }
    }

    func stopLevelPolling() {
        levelTimer?.invalidate()
        levelTimer = nil
        onLevel?(0)
    }

    private func pollLevel() {
        onLevel?(defaults?.double(forKey: VoiceShared.Key.level) ?? 0)
    }
}
