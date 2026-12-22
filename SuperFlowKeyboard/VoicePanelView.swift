//
//  VoicePanelView.swift
//  SuperFlowKeyboard
//
//  Voice screens that replace the keys while speaking:
//    • listening  — ✕ · language ⌄ · red stop, dotted waveform, "Listening..."
//    • processing — spinner while transcribing / converting (✕ cancels)
//    • error      — "Something went wrong. Try recording again." + Record Again
//

import SwiftUI

struct VoiceListeningView: View {
    @ObservedObject var model: KeyboardModel
    let actions: KeyboardActions

    private static let outputIDs: [String] = [
        "gu", "hi", "mr", "bn", "ta", "te", "kn", "ml", "pa",
        "ar", "ru", "el", "ja", "ko", "he", "th",
    ]
    private var choices: [SFLanguage] { Self.outputIDs.map { LanguageCatalog.language(for: $0) } }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: actions.cancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.primary)
                        .frame(width: 46, height: 46)
                        .background(KBStyle.key, in: .circle)
                        .shadow(color: KBStyle.shadow.opacity(0.5), radius: 2, y: 1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel")

                Spacer()
                languageMenu
                Spacer()

                if model.mode == .listening {
                    Button(action: actions.stop) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(.white)
                            .frame(width: 16, height: 16)
                            .frame(width: 78, height: 46)
                            .background(KBStyle.stop, in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Stop and insert")
                } else {
                    Color.clear.frame(width: 78, height: 46)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)

            Spacer(minLength: 6)
            if model.mode == .processing {
                ProgressView()
                    .controlSize(.large)
                    .tint(KBStyle.brand)
                    .frame(height: 64)
            } else {
                DotWaveView(level: model.level, active: model.mode == .listening)
                    .frame(height: 64)
                    .padding(.horizontal, 20)
            }
            Text(statusText)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .padding(.top, 14)
            Spacer(minLength: 6)
        }
        .overlay(alignment: .bottomLeading) { GlobeButton(action: actions.nextKeyboard) }
    }

    private var statusText: String {
        switch model.mode {
        case .connecting: return "Opening SuperFlow..."
        case .processing: return "Processing..."
        default:          return "Listening..."
        }
    }

    private var languageMenu: some View {
        Menu {
            ForEach(choices) { lang in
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
                Text(model.outputLang.displayName).font(.system(size: 17))
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(.secondary)
            .padding(.vertical, 8)
        }
        .accessibilityLabel("Output language, \(model.outputLang.displayName)")
    }
}

struct VoiceErrorView: View {
    let message: String
    let actions: KeyboardActions

    private static let generic = "Something went wrong. Try recording again."

    var body: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            Image(systemName: "exclamationmark.bubble.fill")
                .font(.system(size: 40))
                .foregroundStyle(.orange)
            Text(Self.generic)
                .font(.system(size: 16))
                .multilineTextAlignment(.center)
            if !message.isEmpty && message != Self.generic {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }
            Button(action: actions.mic) {
                Label("Record Again", systemImage: "arrow.counterclockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .frame(height: 44)
                    .background(KBStyle.brand, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topLeading) {
            Button(action: actions.closeError) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 34)
                    .background(KBStyle.key, in: .circle)
            }
            .buttonStyle(.plain)
            .padding(12)
            .accessibilityLabel("Back to keyboard")
        }
        .overlay(alignment: .bottomLeading) { GlobeButton(action: actions.nextKeyboard) }
    }
}

/// Globe shown only on devices where iOS doesn't draw its own switcher.
struct GlobeButton: View {
    let action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) {
                Image(systemName: "globe").font(.system(size: 20)).foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .padding(.leading, 8)
            .accessibilityLabel("Next keyboard")
        }
    }
}

/// Superflow-style dotted waveform: a band of purple dots whose height follows
/// the mic level, fading towards the edges.
struct DotWaveView: View {
    let level: Double
    let active: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !active)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let columns = max(1, Int(size.width / 7))
                let rowsEachSide = 3
                let rowGap = size.height / CGFloat(rowsEachSide * 2 + 2)
                let midY = size.height / 2
                let loud = active ? min(1, max(0.06, level)) : 0.05
                for c in 0..<columns {
                    let x = (CGFloat(c) + 0.5) * size.width / CGFloat(columns)
                    let p = Double(c) / Double(max(columns - 1, 1))
                    let envelope = exp(-pow((p - 0.5) / 0.3, 2))
                    let wobble = 0.55 + 0.45 * sin(t * 5.2 + Double(c) * 0.55) * cos(t * 2.3 + Double(c) * 0.21)
                    let amp = envelope * (0.2 + 0.8 * loud) * wobble
                    let half = Int((amp * Double(rowsEachSide)).rounded())
                    for r in -half...half {
                        let y = midY + CGFloat(r) * rowGap
                        let fade = 1 - Double(abs(r)) / Double(rowsEachSide + 1) * 0.6
                        let edge = 0.3 + 0.7 * envelope
                        let dot = CGRect(x: x - 1.6, y: y - 1.6, width: 3.2, height: 3.2)
                        context.fill(Path(ellipseIn: dot), with: .color(KBStyle.brand.opacity(fade * edge)))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
