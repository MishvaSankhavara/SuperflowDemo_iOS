//
//  SuperFlowVoiceTypingApp.swift
//  SuperFlowVoiceTyping
//

import SwiftUI

struct DictationRequest: Identifiable {
    let id = UUID()
    let input: SFLanguage
    let output: SFLanguage
    let fromKeyboard: Bool
}

@main
struct SuperFlowVoiceTypingApp: App {
    @State private var dictation: DictationRequest?
    @State private var showVoiceSession = false

    init() {
        // Start listening for the keyboard's mic commands as soon as we launch.
        _ = VoiceSessionService.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView(openDictation: { input, output in
                dictation = DictationRequest(input: input, output: output, fromKeyboard: false)
            })
            .fullScreenCover(item: $dictation) { req in
                DictationView(inputLang: req.input,
                              outputLang: req.output,
                              fromKeyboard: req.fromKeyboard,
                              onClose: { dictation = nil })
            }
            .overlay {
                if showVoiceSession {
                    VoiceSessionView(service: VoiceSessionService.shared,
                                     onClose: { showVoiceSession = false })
                }
            }
            .onOpenURL { url in handle(url) }
        }
    }

    /// superflow://session?start=1  — the keyboard's mic button (turns the mic on).
    /// superflow://dictate?in=hi&out=gu — the older in-app dictation hand-off.
    private func handle(_ url: URL) {
        guard url.scheme == "superflow" else { return }
        if url.host == "session" {
            let start = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "start" })?.value == "1"
            dictation = nil
            showVoiceSession = true
            Task { await VoiceSessionService.shared.activate(startListening: start) }
            return
        }
        guard url.host == "dictate" else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let inID  = items.first(where: { $0.name == "in" })?.value  ?? AppConfig.inputLanguageID
        let outID = items.first(where: { $0.name == "out" })?.value ?? AppConfig.outputLanguageID
        dictation = DictationRequest(input: LanguageCatalog.language(for: inID),
                                     output: LanguageCatalog.language(for: outID),
                                     fromKeyboard: true)
    }
}
