//
//  VoiceShared.swift
//  (An identical copy lives in the app AND the keyboard target.)
//
//  iOS doesn't let a keyboard use the microphone, so the SuperFlow app runs a
//  background mic session and talks to the keyboard through:
//    • an App Group UserDefaults suite (state, audio level, transcript), and
//    • Darwin notifications (instant cross-process "pings", no payload).
//

import Foundation

nonisolated enum VoiceShared {
    static let appGroup = "group.ai.languagelearning.tutor.app.SuperFlowVoiceTyping"
    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    // Keyboard → app commands.
    static let cmdStart  = "ai.languagelearning.superflow.cmd.start"
    static let cmdStop   = "ai.languagelearning.superflow.cmd.stop"
    static let cmdCancel = "ai.languagelearning.superflow.cmd.cancel"
    // App → keyboard: "something changed, re-read the shared values".
    static let stateChanged = "ai.languagelearning.superflow.state"

    /// Opened by the keyboard when the app's mic session isn't running yet.
    static let sessionURL = URL(string: "superflow://session?start=1")!

    enum Key {
        static let state      = "voice.state"       // State.rawValue
        static let level      = "voice.level"       // Double 0…1 (mic loudness)
        static let transcript = "voice.transcript"  // last finished transcript
        static let error      = "voice.error"       // last error message
        static let eventID    = "voice.eventID"     // bumps on every done/error event
        static let eventKind  = "voice.eventKind"   // "done" | "error"
        static let eventTime  = "voice.eventTime"   // seconds since 1970
        static let consumedID = "voice.consumedID"  // last event the keyboard handled
        static let heartbeat  = "voice.heartbeat"   // app writes every second while the mic session is alive
    }

    enum State: String { case idle, listening, processing, done, error }

    static func post(_ name: String) {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(name as CFString), nil, nil, true)
    }
}

/// Observes Darwin notifications and calls `handler` on the main actor.
nonisolated final class DarwinObserver: @unchecked Sendable {
    private let handler: @MainActor @Sendable (String) -> Void

    init(names: [String], handler: @escaping @MainActor @Sendable (String) -> Void) {
        self.handler = handler
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()
        for name in names {
            CFNotificationCenterAddObserver(center, observer, { _, observer, cfName, _, _ in
                guard let observer, let cfName else { return }
                let this = Unmanaged<DarwinObserver>.fromOpaque(observer).takeUnretainedValue()
                let name = cfName.rawValue as String
                Task { @MainActor in this.handler(name) }
            }, name as CFString, nil, .deliverImmediately)
        }
    }

    deinit {
        CFNotificationCenterRemoveEveryObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                                Unmanaged.passUnretained(self).toOpaque())
    }
}
