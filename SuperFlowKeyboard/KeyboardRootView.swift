//
//  KeyboardRootView.swift
//  SuperFlowKeyboard
//
//  Auto-converting transliteration keyboard UI. Pick the speaking language and
//  the output script; dictate with iOS's 🎤 (or type) and switch here — the text
//  is transliterated automatically. While converting, a spinner shows with a
//  cancel button.
//

import SwiftUI

struct KeyboardRootView: View {
    @ObservedObject var model: KeyboardModel
    let insertText: (String) -> Void
    let deleteBackward: () -> Void
    let cancelConvert: () -> Void
    let advanceToNextKeyboard: (() -> Void)?

    // Output: non-Latin scripts we can transliterate into (sound → that script).
    private static let outputIDs: Set<String> = [
        "gu", "hi", "mr", "bn", "ta", "te", "kn", "ml", "pa",   // Indian
        "ar", "ru", "el", "ja", "ko", "he", "th",               // Arabic, Russian, Greek, Japanese, Korean, Hebrew, Thai
    ]
    private var outputChoices: [SFLanguage] { LanguageCatalog.all.filter { Self.outputIDs.contains($0.id) } }

    var body: some View {
        VStack(spacing: 10) {
            languageBar
            centerArea
            editRow
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGray6))
    }

    private var languageBar: some View {
        ZStack {
            // Output language picker, centered.
            picker(title: model.outputLang.nativeName, choices: outputChoices, selected: model.outputLang) {
                model.setOutput($0)
            }
            // Engine buttons flank the picker: Apple on the left, Gemini on the right.
            HStack {
                engineButton(.apple)
                Spacer()
                engineButton(.gemini)
            }
        }
    }

    private func picker(title: String, choices: [SFLanguage], selected: SFLanguage,
                        onPick: @escaping (SFLanguage) -> Void) -> some View {
        Menu {
            ForEach(choices) { lang in
                Button {
                    onPick(lang)
                } label: {
                    if lang == selected { Label("\(lang.displayName) · \(lang.nativeName)", systemImage: "checkmark") }
                    else { Text("\(lang.displayName) · \(lang.nativeName)") }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.caption2)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color(.systemBackground), in: .rect(cornerRadius: 8))
        }
    }

    // Center: a big spinner (centered) while converting, with a cancel button
    // pinned to the top-right; otherwise a hint/status line.
    private var centerArea: some View {
        ZStack {
            if model.busy {
                ProgressView()
                    .controlSize(.large)
                    .scaleEffect(1.6)
                    .tint(.accentColor)
            } else {
                Text(model.status)
                    .font(.footnote).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if model.busy {
                Button(action: cancelConvert) {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 34, height: 34)
                        .background(Color(.systemBackground), in: .circle)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop converting")
            }
        }
    }

    // One engine pill (Apple on-device vs Gemini); the selected one is filled.
    private func engineButton(_ e: KeyboardModel.Engine) -> some View {
        let selected = model.engine == e
        return Button { model.setEngine(e) } label: {
            HStack(spacing: 5) {
                Image(systemName: e.icon)
                Text(e.title)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(selected ? Color.accentColor : Color(.systemBackground), in: .capsule)
            .foregroundStyle(selected ? Color.white : Color.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(e.title) engine\(selected ? ", selected" : "")")
    }

    private var editRow: some View {
        HStack(spacing: 12) {
            if let advance = advanceToNextKeyboard {
                Button(action: advance) {
                    Image(systemName: "globe").font(.title3)
                        .frame(width: 48, height: 44)
                        .background(Color(.systemBackground), in: .rect(cornerRadius: 10))
                }.buttonStyle(.plain).accessibilityLabel("Next keyboard")
            }
            Button { deleteBackward() } label: {
                Image(systemName: "delete.left").font(.title3)
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(Color(.systemBackground), in: .rect(cornerRadius: 10))
            }.buttonStyle(.plain)
            Button { insertText(" ") } label: {
                Text("space").font(.subheadline)
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(Color(.systemBackground), in: .rect(cornerRadius: 10))
            }.buttonStyle(.plain)
            Button { insertText("\n") } label: {
                Image(systemName: "return").font(.title3)
                    .frame(maxWidth: .infinity).frame(height: 44)
                    .background(Color(.systemBackground), in: .rect(cornerRadius: 10))
            }.buttonStyle(.plain)
        }
    }
}
