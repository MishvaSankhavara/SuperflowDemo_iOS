//
//  KeyboardRootView.swift
//  SuperFlowKeyboard
//
//  QWERTY transliteration keyboard: type roman letters and each word converts
//  into the chosen script (local ICU) when you press space. The top bar shows
//  the output-language dropdown, centred.
//

import SwiftUI

struct KeyboardRootView: View {
    @ObservedObject var model: KeyboardModel
    let actions: KeyboardActions

    var body: some View {
        Group {
            switch model.mode {
            case .keyboard:
                VStack(spacing: 0) {
                    topBar
                    KeyboardKeysView(model: model, actions: actions)
                }
            case .error(let message):
                VoiceErrorView(message: message, actions: actions)
            case .connecting, .listening, .processing:
                VoiceListeningView(model: model, actions: actions)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(KBStyle.background)
    }

    // Output-language dropdown, centred. (Conversion is local ICU, on space.)
    private var topBar: some View {
        HStack {
            Spacer()
            Menu {
                ForEach(Self.outputChoices) { lang in
                    Button {
                        model.setOutput(lang)
                    } label: {
                        if lang == model.outputLang {
                            Label("\(lang.displayName) · \(lang.nativeName)", systemImage: "checkmark")
                        } else {
                            Text("\(lang.displayName) · \(lang.nativeName)")
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(model.outputLang.nativeName).font(.system(size: 17, weight: .semibold))
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(KBStyle.brand)
                .padding(.horizontal, 16).padding(.vertical, 7)
                .background(KBStyle.key, in: .capsule)
                .shadow(color: KBStyle.shadow, radius: 0, x: 0, y: 1)
            }
            .accessibilityLabel("Output language, \(model.outputLang.displayName)")
            Spacer()
        }
        .overlay(alignment: .trailing) {
            // Custom mic, top-right. Tapping it starts dictation (via the app);
            // the spoken text comes back and auto-converts into the chosen script.
            Button(action: actions.mic) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(KBStyle.brand)
                    .frame(width: 40, height: 40)
                    .background(KBStyle.key, in: .circle)
                    .shadow(color: KBStyle.shadow, radius: 0, x: 0, y: 1)
            }
            .accessibilityLabel("Dictate")
        }
        .padding(.horizontal, 8)
        .frame(height: 48)
    }

    // Scripts the keyboard can transliterate into (ICU).
    private static let outputIDs = ["gu", "hi", "mr", "bn", "ta", "te", "kn", "ml", "pa",
                                    "ar", "ru", "el", "ja", "ko", "he", "th"]
    private static var outputChoices: [SFLanguage] { outputIDs.map { LanguageCatalog.language(for: $0) } }
}
