//
//  KeyboardRootView.swift
//  SuperFlowKeyboard
//
//  Auto-converting transliteration keyboard UI. Pick the speaking language and
//  the output script; dictate with iOS's 🎤 (or type) and switch here — the text
//  is transliterated automatically. "Convert now" is a manual fallback.
//

import SwiftUI

struct KeyboardRootView: View {
    @ObservedObject var model: KeyboardModel
    let insertText: (String) -> Void
    let deleteBackward: () -> Void
    let convertNow: () -> Void
    let advanceToNextKeyboard: (() -> Void)?

    // Output: scripts Google Input Tools / Gemini handle well.
    private static let outputIDs: Set<String> = ["gu", "hi", "mr", "bn", "ta", "te", "kn", "ml", "pa"]
    private var outputChoices: [SFLanguage] { LanguageCatalog.all.filter { Self.outputIDs.contains($0.id) } }
    private var inputChoices: [SFLanguage] { LanguageCatalog.all }   // speak any language

    var body: some View {
        VStack(spacing: 10) {
            languageBar
            statusRow
            Spacer(minLength: 0)
            manualButton
            editRow
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGray6))
    }

    private var languageBar: some View {
        HStack(spacing: 8) {
            picker(title: model.inputLang.displayName, choices: inputChoices, selected: model.inputLang) {
                model.setInput($0)
            }
            Image(systemName: "arrow.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            picker(title: model.outputLang.nativeName, choices: outputChoices, selected: model.outputLang) {
                model.setOutput($0)
            }
            Spacer()
            if let advance = advanceToNextKeyboard {
                Button(action: advance) { Image(systemName: "globe").font(.title3) }
                    .buttonStyle(.plain).accessibilityLabel("Next keyboard")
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

    private var statusRow: some View {
        HStack(spacing: 6) {
            if model.busy { ProgressView().controlSize(.small) }
            Text(model.busy ? "Converting…" : model.status)
                .font(.footnote).foregroundStyle(.secondary).lineLimit(2)
            Spacer()
        }
    }

    private var manualButton: some View {
        Button(action: convertNow) {
            HStack {
                Image(systemName: "character.cursor.ibeam")
                Text("Convert now")
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity).frame(height: 44)
            .background(Color.accentColor.opacity(0.14), in: .rect(cornerRadius: 11))
            .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .disabled(model.busy)
    }

    private var editRow: some View {
        HStack(spacing: 12) {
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
