//
//  SpeechDictator.swift
//  SuperFlowVoiceTyping
//
//  Live speech-to-text using AVAudioEngine + SFSpeechRecognizer. This lives in
//  the APP (not the keyboard) because iOS does not allow keyboard extensions to
//  use the microphone. The keyboard hands off to the app to record.
//

import Foundation
import Combine
import Speech
import AVFoundation

@MainActor
final class SpeechDictator: ObservableObject {
    @Published var transcript: String = ""
    @Published var isRecording: Bool = false
    @Published var errorMessage: String?

    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?

    static func supportedSpeechLocaleIDs() -> Set<String> {
        Set(SFSpeechRecognizer.supportedLocales().map { $0.identifier })
    }

    func start(localeID: String) {
        guard !isRecording else { return }
        // Only one mic owner at a time: hand the mic over from the keyboard session.
        if VoiceSessionService.shared.isActive { VoiceSessionService.shared.endSession() }
        errorMessage = nil
        transcript = ""

        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeID))
        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognition isn't available for \(localeID)."
            return
        }
        self.recognizer = recognizer

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            errorMessage = "Audio session error: \(error.localizedDescription)"
            return
        }

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            errorMessage = "Microphone error: \(error.localizedDescription)"
            cleanupAudio()
            return
        }

        isRecording = true

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                    if result.isFinal { self.stop() }
                }
                if let error {
                    if self.transcript.isEmpty {
                        self.errorMessage = error.localizedDescription
                    }
                    self.stop()
                }
            }
        }
    }

    func stop() {
        guard isRecording else { return }
        cleanupAudio()
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
        isRecording = false
    }

    private func cleanupAudio() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
