//
//  VoiceSessionService.swift
//  SuperFlowVoiceTyping
//
//  The SuperFlow keyboard's microphone. iOS forbids keyboards from recording,
//  so — like Superflow / Wispr Flow — the APP keeps a mic session open in the
//  background (UIBackgroundModes: audio). The keyboard sends start/stop/cancel
//  via Darwin notifications; the app transcribes and writes the text into the
//  shared App Group, where the keyboard picks it up and transliterates it.
//
//  A session can only *begin* while the app is in the foreground (iOS rule),
//  which is why the keyboard opens the app once; after that it keeps working
//  from the background until it's turned off or sits idle for 10 minutes.
//

import Foundation
import AVFoundation
import Speech
import Combine

@MainActor
final class VoiceSessionService: ObservableObject {
    static let shared = VoiceSessionService()

    /// The mic session (audio engine) is running.
    @Published private(set) var isActive = false
    @Published private(set) var state: VoiceShared.State = .idle
    @Published private(set) var lastError: String?

    private let capture = AudioCapture()
    private let defaults = VoiceShared.defaults
    private var observer: DarwinObserver?
    private var heartbeatTimer: Timer?
    private var levelTimer: Timer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var finishTask: Task<Void, Never>?
    private var attempt = 0                 // ignores late callbacks from old recognitions
    private var latestText = ""
    private var lastActivity = Date()
    private static let idleLimit: TimeInterval = 10 * 60

    private init() {
        observer = DarwinObserver(names: [VoiceShared.cmdStart, VoiceShared.cmdStop, VoiceShared.cmdCancel]) { [weak self] name in
            self?.handleCommand(name)
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
                                               object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            let service = self
            Task { @MainActor in
                service?.endSession(reason: "The mic was interrupted by a call or another app. Tap the mic to start again.")
            }
        }
        // A fresh launch never has a live session.
        defaults?.set(0.0, forKey: VoiceShared.Key.heartbeat)
        writeState(.idle)
    }

    // MARK: - Session

    /// Turns the mic session on (call while the app is in the foreground).
    func activate(startListening listen: Bool) async {
        guard await Permissions.ensureGranted() else {
            fail("Allow Microphone and Speech Recognition for SuperFlow in Settings, then try again.")
            return
        }
        if !isActive {
            do {
                let session = AVAudioSession.sharedInstance()
                // .duckOthers (not .mixWithOthers) so this app keeps mic priority
                // while it records in the background behind another app.
                try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
                try session.setActive(true, options: .notifyOthersOnDeactivation)
                try capture.start()
            } catch {
                fail("Couldn't start the microphone: \(error.localizedDescription)")
                return
            }
            isActive = true
            lastError = nil
            lastActivity = Date()
            startHeartbeat()
            NSLog("[SuperFlow] mic session started")
        }
        if listen { startListening() }
    }

    /// Turns the mic session off.
    func endSession(reason: String? = nil) {
        let wasBusy = state == .listening || state == .processing
        resetRecognition()
        capture.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        defaults?.set(0.0, forKey: VoiceShared.Key.heartbeat)
        let wasActive = isActive
        isActive = false
        if wasBusy, let reason { fail(reason) } else if wasActive { writeState(.idle) }
        NSLog("[SuperFlow] mic session ended")
    }

    // MARK: - Commands from the keyboard

    private func handleCommand(_ name: String) {
        switch name {
        case VoiceShared.cmdStart:  startListening()
        case VoiceShared.cmdStop:   stopListening()
        case VoiceShared.cmdCancel: cancelListening()
        default: break
        }
    }

    func startListening() {
        guard isActive, capture.isRunning else {
            fail("The SuperFlow mic is off. Tap the mic to turn it on again.")
            return
        }
        resetRecognition()
        guard let recognizer = Self.makeRecognizer(), recognizer.isAvailable else {
            fail("Speech recognition isn't available right now. Check your connection and try again.")
            return
        }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }

        let current = attempt
        latestText = ""
        self.request = request
        capture.setSink(request)
        let deliver: @Sendable (Int, String?, Bool, String?) -> Void = { [weak self] id, text, isFinal, error in
            let service = self
            Task { @MainActor in service?.onRecognition(attempt: id, text: text, isFinal: isFinal, error: error) }
        }
        task = recognizer.recognitionTask(with: request,
                                          resultHandler: Self.resultHandler(attempt: current, deliver: deliver))
        lastActivity = Date()
        writeState(.listening)
        startLevelUpdates()
        NSLog("[SuperFlow] listening (\(recognizer.locale.identifier), on-device: \(request.requiresOnDeviceRecognition))")
    }

    func stopListening() {
        guard state == .listening else { return }
        let s = capture.stats
        NSLog("[SuperFlow] stop: fed %d buffers to recognizer, peak RMS %.4f", s.buffers, s.peak)
        capture.setSink(nil)
        request?.endAudio()
        stopLevelUpdates()
        writeState(.processing)
        // Use what we have if the final result is slow to arrive.
        let current = attempt
        finishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard let self, self.attempt == current else { return }
            self.finish()
        }
    }

    func cancelListening() {
        guard state == .listening || state == .processing else { return }
        resetRecognition()
        writeState(.idle)
    }

    // MARK: - Recognition

    private static func makeRecognizer() -> SFSpeechRecognizer? {
        // Indian English writes English *and* romanised Indian speech (“kem chho”),
        // which the keyboard then transliterates into the chosen script by sound.
        // Prefer a locale that supports ON-DEVICE recognition — server recognition
        // doesn't work while the app records in the background, and comes back empty.
        let preferred = ["en-IN", "en-US", "en-GB", "en-AU"]
        for id in preferred {
            if let r = SFSpeechRecognizer(locale: Locale(identifier: id)), r.supportsOnDeviceRecognition {
                return r
            }
        }
        return SFSpeechRecognizer(locale: Locale(identifier: "en-IN"))
            ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    }

    nonisolated private static func resultHandler(
        attempt: Int,
        deliver: @escaping @Sendable (Int, String?, Bool, String?) -> Void
    ) -> @Sendable (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        { result, error in
            deliver(attempt, result?.bestTranscription.formattedString, result?.isFinal ?? false, error?.localizedDescription)
        }
    }

    private func onRecognition(attempt id: Int, text: String?, isFinal: Bool, error: String?) {
        guard id == attempt else { return }
        if let text, !text.isEmpty { latestText = text }
        if isFinal { finish(); return }
        if let error {
            NSLog("[SuperFlow] recognition error: \(error)")
            if state == .processing || !latestText.isEmpty { finish() }
            else { fail("Something went wrong. Try recording again.") }
        }
    }

    private func finish() {
        guard state == .listening || state == .processing else { return }
        let text = latestText.trimmingCharacters(in: .whitespacesAndNewlines)
        resetRecognition()
        lastActivity = Date()
        guard !text.isEmpty else { fail("Didn't catch that. Try recording again."); return }
        publishEvent(kind: .done, transcript: text, error: "")
        NSLog("[SuperFlow] transcript ready (\(text.count) chars)")
    }

    private func fail(_ message: String) {
        resetRecognition()
        lastError = message
        publishEvent(kind: .error, transcript: "", error: message)
        NSLog("[SuperFlow] voice error: \(message)")
    }

    private func resetRecognition() {
        attempt += 1
        finishTask?.cancel()
        finishTask = nil
        capture.setSink(nil)
        task?.cancel()
        task = nil
        request = nil
        stopLevelUpdates()
    }

    // MARK: - Shared state

    private func publishEvent(kind: VoiceShared.State, transcript: String, error: String) {
        let next = (defaults?.integer(forKey: VoiceShared.Key.eventID) ?? 0) + 1
        defaults?.set(transcript, forKey: VoiceShared.Key.transcript)
        defaults?.set(error, forKey: VoiceShared.Key.error)
        defaults?.set(kind.rawValue, forKey: VoiceShared.Key.eventKind)
        defaults?.set(Date().timeIntervalSince1970, forKey: VoiceShared.Key.eventTime)
        defaults?.set(next, forKey: VoiceShared.Key.eventID)
        writeState(kind)
    }

    private func writeState(_ newState: VoiceShared.State) {
        state = newState
        defaults?.set(newState.rawValue, forKey: VoiceShared.Key.state)
        VoiceShared.post(VoiceShared.stateChanged)
    }

    private func startHeartbeat() {
        heartbeatTimer?.invalidate()
        beat()
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.beat() }
        }
    }

    private func beat() {
        guard isActive else { return }
        if !capture.isRunning { endSession(reason: "The mic stopped. Tap the mic to start again."); return }
        let busy = state == .listening || state == .processing
        if !busy, Date().timeIntervalSince(lastActivity) > Self.idleLimit { endSession(); return }
        defaults?.set(Date().timeIntervalSince1970, forKey: VoiceShared.Key.heartbeat)
    }

    private func startLevelUpdates() {
        levelTimer?.invalidate()
        levelTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.defaults?.set(Double(self.capture.level), forKey: VoiceShared.Key.level)
            }
        }
    }

    private func stopLevelUpdates() {
        levelTimer?.invalidate()
        levelTimer = nil
        defaults?.set(0.0, forKey: VoiceShared.Key.level)
    }
}

/// Runs the audio engine off the main actor: measures loudness for the
/// keyboard's waveform and feeds buffers to the active recognition request.
nonisolated final class AudioCapture: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var sink: SFSpeechAudioBufferRecognitionRequest?
    private var smoothed: Float = 0
    private var appended = 0        // buffers fed to the recognizer this recognition
    private var peak: Float = 0     // loudest RMS seen while feeding

    var isRunning: Bool { engine.isRunning }
    var level: Float { lock.withLock { smoothed } }
    /// Diagnostics for the current recognition: how many buffers were fed and how loud.
    var stats: (buffers: Int, peak: Float) { lock.withLock { (appended, peak) } }

    func setSink(_ request: SFSpeechAudioBufferRecognitionRequest?) {
        lock.withLock {
            sink = request
            if request != nil { appended = 0; peak = 0 }     // reset for a new recognition
        }
    }

    func start() throws {
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.process(buffer)
        }
        engine.prepare()
        try engine.start()
    }

    func stop() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        lock.withLock { sink = nil; smoothed = 0 }
    }

    private func process(_ buffer: AVAudioPCMBuffer) {
        var rms: Float = 0
        if let samples = buffer.floatChannelData?[0] {
            let count = Int(buffer.frameLength)
            if count > 0 {
                var sum: Float = 0
                for i in 0..<count { sum += samples[i] * samples[i] }
                rms = (sum / Float(count)).squareRoot()
            }
        }
        let db = 20 * log10(max(rms, 0.000_01))
        let normalized = max(0, min(1, (db + 50) / 40))     // -50 dB…-10 dB → 0…1
        lock.lock()
        smoothed = smoothed * 0.55 + normalized * 0.45
        let target = sink
        if target != nil { appended += 1; peak = max(peak, rms) }
        lock.unlock()
        target?.append(buffer)
    }
}
