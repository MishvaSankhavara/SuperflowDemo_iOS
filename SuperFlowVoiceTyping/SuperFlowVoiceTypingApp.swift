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
            .onOpenURL { url in handle(url) }
        }
    }

    /// Handles superflow://dictate?in=hi&out=gu  (from the keyboard hand-off).
    private func handle(_ url: URL) {
        guard url.scheme == "superflow", url.host == "dictate" else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let inID  = items.first(where: { $0.name == "in" })?.value  ?? AppConfig.inputLanguageID
        let outID = items.first(where: { $0.name == "out" })?.value ?? AppConfig.outputLanguageID
        dictation = DictationRequest(input: LanguageCatalog.language(for: inID),
                                     output: LanguageCatalog.language(for: outID),
                                     fromKeyboard: true)
    }
}
