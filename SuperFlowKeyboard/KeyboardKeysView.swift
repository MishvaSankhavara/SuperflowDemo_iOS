//
//  KeyboardKeysView.swift
//  SuperFlowKeyboard
//
//  Standard QWERTY layout (letters / 123 / #+= / emoji) styled like the iOS
//  keyboard: white keys, light-grey background, “Superflow” on the space bar.
//

import SwiftUI
import UIKit

/// Shared colours for the keyboard UI.
enum KBStyle {
    static let brand = Color(red: 0.36, green: 0.36, blue: 0.91)          // SuperFlow purple
    static let stop  = Color(red: 0.87, green: 0.30, blue: 0.29)          // recording red
    static let background = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(white: 0.11, alpha: 1)
                                      : UIColor(red: 0.886, green: 0.894, blue: 0.914, alpha: 1)
    })
    static let key = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(white: 0.35, alpha: 1) : .white
    })
    static let keyPressed = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(white: 0.24, alpha: 1) : UIColor(white: 0.80, alpha: 1)
    })
    static let shadow = Color.black.opacity(0.28)
}

/// Callbacks from the views to the controller.
struct KeyboardActions {
    let insert: (String) -> Void
    let deleteBackward: () -> Void
    let returnKey: () -> Void
    let space: () -> Void
    let mic: () -> Void
    let stop: () -> Void
    let cancel: () -> Void
    let closeError: () -> Void
    let nextKeyboard: (() -> Void)?
}

struct KeyboardKeysView: View {
    @ObservedObject var model: KeyboardModel
    let actions: KeyboardActions

    @State private var lastShiftTap: Date?

    static let keyHeight: CGFloat = 43
    static let rowGap: CGFloat = 11
    private let keyGap: CGFloat = 6
    private let sidePad: CGFloat = 3

    private static let emojis = [
        "😀", "😂", "🥹", "😊", "😍", "😘", "😎", "🤩",
        "🙏", "👍", "👏", "🙌", "💪", "🤝", "👌", "✌️",
        "❤️", "🧡", "💛", "💚", "💙", "💜", "🔥", "✨",
        "🎉", "🥳", "😅", "😉", "🤔", "😴", "😢", "😭",
        "😡", "😇", "🙂", "🙃", "😋", "🤗", "🌸", "🌟",
        "☕️", "🍕", "🎂", "🎁", "📞", "✅", "❌", "💯",
    ]

    var body: some View {
        GeometryReader { geo in
            let unit = (geo.size.width - sidePad * 2 - keyGap * 9) / 10
            VStack(spacing: Self.rowGap) {
                switch model.layer {
                case .letters: letterRows(unit)
                case .numbers: symbolRows(unit, numbers: true)
                case .symbols: symbolRows(unit, numbers: false)
                case .emoji:   emojiGrid
                }
                bottomRow(unit)
            }
            .padding(.horizontal, sidePad)
        }
    }

    // MARK: Rows

    @ViewBuilder private func letterRows(_ unit: CGFloat) -> some View {
        row(Array("qwertyuiop"), unit)
        row(Array("asdfghjkl"), unit)
        HStack(spacing: 0) {
            KeyCap(width: unit * 1.3, action: shiftTapped) {
                Image(systemName: shiftIcon).font(.system(size: 18))
            }
            .accessibilityLabel("Shift")
            Spacer(minLength: 0)
            HStack(spacing: keyGap) {
                ForEach(Array("zxcvbnm"), id: \.self) { letterKey($0, unit) }
            }
            Spacer(minLength: 0)
            DeleteKey(width: unit * 1.3, action: actions.deleteBackward)
        }
    }

    @ViewBuilder private func symbolRows(_ unit: CGFloat, numbers: Bool) -> some View {
        plainRow(Array(numbers ? "1234567890" : "[]{}#%^*+="), width: unit)
        plainRow(Array(numbers ? "-/:;()$&@\"" : "_\\|~<>€£¥•"), width: unit)
        HStack(spacing: 0) {
            KeyCap(width: unit * 1.3, action: { model.layer = numbers ? .symbols : .numbers }) {
                Text(numbers ? "#+=" : "123").font(.system(size: 16))
            }
            Spacer(minLength: 0)
            plainRow(Array(".,?!'"), width: unit * 1.38)
            Spacer(minLength: 0)
            DeleteKey(width: unit * 1.3, action: actions.deleteBackward)
        }
    }

    private var emojiGrid: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 8), spacing: 4) {
                ForEach(Self.emojis, id: \.self) { emoji in
                    Button { actions.insert(emoji) } label: {
                        Text(emoji).font(.system(size: 28)).frame(maxWidth: .infinity, minHeight: 38)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: Self.keyHeight * 3 + Self.rowGap * 2)
    }

    private func bottomRow(_ unit: CGFloat) -> some View {
        HStack(spacing: keyGap) {
            KeyCap(width: unit * 1.25, action: { model.layer = model.layer == .letters ? .numbers : .letters }) {
                Text(model.layer == .letters ? "123" : "ABC").font(.system(size: 16))
            }
            if let next = actions.nextKeyboard {
                KeyCap(width: unit * 1.1, action: next) { Image(systemName: "globe").font(.system(size: 18)) }
                    .accessibilityLabel("Next keyboard")
            }
            KeyCap(width: unit * 1.25, action: { model.layer = model.layer == .emoji ? .letters : .emoji }) {
                Image(systemName: model.layer == .emoji ? "keyboard" : "face.smiling").font(.system(size: 19))
            }
            .accessibilityLabel(model.layer == .emoji ? "Letters" : "Emoji")
            KeyCap(width: nil, action: actions.space) {
                Text("Superflow").font(.system(size: 16))
            }
            .accessibilityLabel("Space")
            if model.layer == .emoji {
                DeleteKey(width: unit * 2.2, action: actions.deleteBackward)
            } else {
                KeyCap(width: unit * 2.2, action: actions.returnKey) {
                    Image(systemName: "return").font(.system(size: 19))
                }
                .accessibilityLabel("Return")
            }
        }
    }

    // MARK: Keys

    private func row(_ letters: [Character], _ unit: CGFloat) -> some View {
        HStack(spacing: keyGap) {
            ForEach(letters, id: \.self) { letterKey($0, unit) }
        }
        .frame(maxWidth: .infinity)
    }

    private func plainRow(_ chars: [Character], width: CGFloat) -> some View {
        HStack(spacing: keyGap) {
            ForEach(chars, id: \.self) { c in
                KeyCap(width: width, action: { actions.insert(String(c)) }) {
                    Text(String(c)).font(.system(size: 22))
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func letterKey(_ c: Character, _ unit: CGFloat) -> some View {
        let text = model.shift == .off ? String(c) : String(c).uppercased()
        return KeyCap(width: unit, action: { actions.insert(text) }) {
            Text(text).font(.system(size: 23))
        }
    }

    private var shiftIcon: String {
        switch model.shift {
        case .off: return "shift"
        case .on: return "shift.fill"
        case .locked: return "capslock.fill"
        }
    }

    /// Tap = shift for one letter; double-tap = caps lock; tap again = off.
    private func shiftTapped() {
        let now = Date()
        if let last = lastShiftTap, now.timeIntervalSince(last) < 0.35, model.shift == .on {
            model.shift = .locked
        } else {
            model.shift = model.shift == .off ? .on : .off
        }
        lastShiftTap = now
    }
}

/// One key: white rounded rectangle with a 1-pt shadow, darker while pressed.
struct KeyCap<Label: View>: View {
    let width: CGFloat?
    var height: CGFloat = KeyboardKeysView.keyHeight
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button(action: action) {
            label()
                .foregroundStyle(Color.primary)
                .frame(maxWidth: width ?? .infinity)
                .frame(width: width, height: height)
        }
        .buttonStyle(KeyButtonStyle())
    }
}

struct KeyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? KBStyle.keyPressed : KBStyle.key, in: .rect(cornerRadius: 6))
            .shadow(color: KBStyle.shadow, radius: 0, x: 0, y: 1)
            .contentShape(.rect)
    }
}

/// Delete key: deletes once on touch, then repeats while held.
struct DeleteKey: View {
    let width: CGFloat
    let action: () -> Void

    @State private var pressed = false
    @State private var repeatTask: Task<Void, Never>?

    var body: some View {
        Image(systemName: pressed ? "delete.left.fill" : "delete.left")
            .font(.system(size: 19))
            .foregroundStyle(Color.primary)
            .frame(width: width, height: KeyboardKeysView.keyHeight)
            .background(pressed ? KBStyle.keyPressed : KBStyle.key, in: .rect(cornerRadius: 6))
            .shadow(color: KBStyle.shadow, radius: 0, x: 0, y: 1)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        action()
                        repeatTask = Task {
                            try? await Task.sleep(for: .milliseconds(450))
                            while !Task.isCancelled && pressed {
                                action()
                                try? await Task.sleep(for: .milliseconds(80))
                            }
                        }
                    }
                    .onEnded { _ in
                        pressed = false
                        repeatTask?.cancel()
                        repeatTask = nil
                    }
            )
            .accessibilityLabel("Delete")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}
