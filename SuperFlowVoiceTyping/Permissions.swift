//
//  Permissions.swift
//  SuperFlowVoiceTyping
//
//  Microphone + speech-recognition permission helpers.
//

import Foundation
import Speech
import AVFoundation

enum Permissions {
    static func isGranted() -> Bool {
        SFSpeechRecognizer.authorizationStatus() == .authorized &&
        AVAudioApplication.shared.recordPermission == .granted
    }

    /// Requests both permissions if needed; returns true only if both are granted.
    @discardableResult
    static func ensureGranted() async -> Bool {
        let speech = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0 == .authorized) }
        }
        let mic = await withCheckedContinuation { cont in
            AVAudioApplication.requestRecordPermission { cont.resume(returning: $0) }
        }
        return speech && mic
    }
}
