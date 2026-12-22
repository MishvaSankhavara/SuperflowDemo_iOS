//
//  KeyboardViewController.swift
//  SuperFlowKeyboard
//
//  Auto-converting transliteration keyboard. You dictate (iOS 🎤) or type English
//  into the field, then switch to SuperFlow — it automatically transliterates the
//  text before the cursor into the chosen script. No microphone, no app redirect.
//  (Needs "Allow Full Access" for the network call.)
//

import UIKit
import SwiftUI

final class KeyboardViewController: UIInputViewController {

    private let model = KeyboardModel()
    private var hosting: UIHostingController<KeyboardRootView>?
    private var heightConstraint: NSLayoutConstraint?

    private var autoWork: DispatchWorkItem?
    private var convertTask: Task<Void, Never>?
    private var generation = 0          // bumped to invalidate cancelled/superseded work
    private var lastHandled = ""        // guards against reconverting our own output

    override func viewDidLoad() {
        super.viewDidLoad()

        let root = KeyboardRootView(
            model: model,
            insertText: { [weak self] text in self?.textDocumentProxy.insertText(text) },
            deleteBackward: { [weak self] in self?.textDocumentProxy.deleteBackward() },
            cancelConvert: { [weak self] in self?.cancelConvert() },
            advanceToNextKeyboard: needsInputModeSwitchKey
                ? { [weak self] in self?.advanceToNextInputMode() }
                : nil
        )

        let hc = UIHostingController(rootView: root)
        hc.view.backgroundColor = .clear
        addChild(hc)
        view.addSubview(hc.view)
        hc.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            hc.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hc.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hc.view.topAnchor.constraint(equalTo: view.topAnchor),
            hc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        hc.didMove(toParent: self)
        self.hosting = hc
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if heightConstraint == nil {
            let c = view.heightAnchor.constraint(equalToConstant: 250)
            c.priority = UILayoutPriority(999)
            c.isActive = true
            heightConstraint = c
        }
        // When the user switches TO SuperFlow (e.g. after dictating), auto-convert.
        scheduleAutoConvert(delay: 0.35)
    }

    // Fired whenever the field's text changes (including iOS dictation inserting).
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        scheduleAutoConvert(delay: 0.7)
    }

    private func scheduleAutoConvert(delay: TimeInterval) {
        autoWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.performConvert() }
        autoWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func performConvert() {
        if model.busy { return }

        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let source = model.inputLang.id
        let target = model.outputLang.id
        let engine = model.engine

        // Convert ONLY the trailing un-converted run (the new line/words), not the
        // whole field — so earlier, already-converted text is left alone.
        let tail = ScriptUtil.pendingTail(before, scriptFor: target)
        guard !tail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              ScriptUtil.needsConversion(tail, scriptFor: target),
              tail != lastHandled else { return }

        generation += 1
        let gen = generation
        model.busy = true

        convertTask = Task { [weak self] in
            let start = Date()
            let out = await Transliterator.transliterate(tail, from: source, to: target, engine: engine)
            // Keep the spinner (and its cancel button) on screen long enough to see.
            let remaining = 0.4 - Date().timeIntervalSince(start)
            if remaining > 0 { try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000)) }
            await MainActor.run {
                // Skip if this conversion was cancelled or superseded by a newer one.
                guard let self, gen == self.generation else { return }
                if out.text != tail {
                    for _ in 0..<tail.count { self.textDocumentProxy.deleteBackward() }
                    self.textDocumentProxy.insertText(out.text)
                }
                self.lastHandled = out.text        // don't reconvert our own output
                self.model.busy = false
                self.model.status = "Converted ✓ · \(out.used)"
            }
        }
    }

    /// Cancels an in-progress conversion (the "✕" button). Leaves `lastHandled`
    /// untouched so the next sentence — or the same one again — still converts.
    private func cancelConvert() {
        autoWork?.cancel()
        convertTask?.cancel()
        convertTask = nil
        generation += 1          // invalidate the in-flight conversion
        model.busy = false
        model.status = "Stopped."
    }
}
