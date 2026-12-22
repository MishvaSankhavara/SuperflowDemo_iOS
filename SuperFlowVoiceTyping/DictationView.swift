//
//  DictationView.swift
//  SuperFlowVoiceTyping
//
//  The dictation screen. Opened either from the app, or from the keyboard via
//  the "superflow://dictate" URL. Records speech, translates to the output
//  language with Google, copies the result to the clipboard, and tells the
//  user to tap the system "‹ Back" pill to return and paste.
//

import SwiftUI
import UIKit

struct DictationView: View {
    let inputLang: SFLanguage
    let outputLang: SFLanguage
    /// True when launched from the keyboard hand-off (shows "return & paste" hint).
    let fromKeyboard: Bool
    var onClose: (() -> Void)?

    @StateObject private var dictator = SpeechDictator()
    @State private var phase: Phase = .idle
    @State private var result: String = ""
    @State private var status: String = ""
    @State private var copied = false

    private enum Phase { case idle, recording, translating, done }

    var body: some View {
        VStack(spacing: 24) {
            languageHeader

            resultCard

            Spacer()

            if copied {
                copiedBanner
            }

            micButton

            controls
        }
        .padding(24)
        .task { await begin() }
        .onDisappear { dictator.stop() }
    }

    private var languageHeader: some View {
        HStack(spacing: 10) {
            tag(inputLang.nativeName, "Speak")
            Image(systemName: "arrow.right").foregroundStyle(.secondary)
            tag(outputLang.nativeName, "Type")
            Spacer()
            if let onClose {
                Button { onClose() } label: { Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.secondary) }
            }
        }
    }

    private func tag(_ text: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(caption.uppercased()).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
            Text(text).font(.headline)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 10))
    }

    private var resultCard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !dictator.transcript.isEmpty {
                    labeled("Heard (\(inputLang.displayName))", dictator.transcript, .secondary)
                }
                if !result.isEmpty {
                    labeled("Result (\(outputLang.displayName))", result, .primary, big: true)
                }
                if dictator.transcript.isEmpty && result.isEmpty {
                    Text(status).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                }
                if let err = dictator.errorMessage {
                    Text(err).font(.footnote).foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 260)
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 16))
    }

    private func labeled(_ caption: String, _ text: String, _ color: Color, big: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(caption).font(.caption).foregroundStyle(.secondary)
            Text(text).font(big ? .title2.weight(.semibold) : .body).foregroundStyle(color)
        }
    }

    private var copiedBanner: some View {
        VStack(spacing: 4) {
            Label("Copied to clipboard", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.headline)
            if fromKeyboard {
                Text("Tap “‹ Back” at the top-left to return, then tap **Paste result** on the SuperFlow keyboard.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            } else {
                Text("Paste it anywhere with ⌘V / long-press → Paste.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.green.opacity(0.12), in: .rect(cornerRadius: 14))
    }

    private var micButton: some View {
        Button {
            toggle()
        } label: {
            ZStack {
                Circle().fill(phase == .recording ? Color.red : Color.accentColor)
                    .frame(width: 92, height: 92)
                    .shadow(radius: phase == .recording ? 10 : 0)
                if phase == .translating {
                    ProgressView().tint(.white).scaleEffect(1.3)
                } else {
                    Image(systemName: phase == .recording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 34)).foregroundStyle(.white)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(phase == .translating)
    }

    private var controls: some View {
        HStack {
            Text(status).font(.footnote).foregroundStyle(.secondary)
            Spacer()
            if phase == .done || !result.isEmpty {
                Button {
                    result = ""; copied = false; status = "Tap the mic to speak"
                } label: { Label("Again", systemImage: "arrow.counterclockwise") }
            }
        }
        .frame(height: 24)
    }

    // MARK: - Flow

    private func begin() async {
        // Ensure we have permission; if granted, auto-start recording.
        let ok = await Permissions.ensureGranted()
        guard ok else {
            status = "Microphone/Speech permission needed — grant it on the home screen."
            return
        }
        startRecording()
    }

    private func toggle() {
        switch phase {
        case .idle, .done:
            startRecording()
        case .recording:
            dictator.stop()
            finishAndTranslate()
        case .translating:
            break
        }
    }

    private func startRecording() {
        result = ""; copied = false
        dictator.start(localeID: inputLang.speechLocale)
        if dictator.isRecording {
            phase = .recording
            status = "Listening… tap to stop"
        } else {
            status = dictator.errorMessage ?? "Couldn't start recording"
            phase = .idle
        }
    }

    private func finishAndTranslate() {
        let text = dictator.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { phase = .idle; status = "Didn't catch that — try again"; return }
        if inputLang.id == outputLang.id {
            deliver(text); return
        }
        phase = .translating; status = "Translating…"
        Task {
            do {
                let out = try await GoogleTranslator.translate(text, from: inputLang.id, to: outputLang.id)
                deliver(out)
            } catch {
                status = "Translation failed: \(error.localizedDescription)"
                deliver(text)
            }
        }
    }

    private func deliver(_ text: String) {
        result = text
        UIPasteboard.general.string = text
        copied = true
        phase = .done
        status = "Done"
    }
}
