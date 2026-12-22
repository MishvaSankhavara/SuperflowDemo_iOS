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
    private var lastHandled = ""        // guards against reconverting our own output

    override func viewDidLoad() {
        super.viewDidLoad()

        let root = KeyboardRootView(
            model: model,
            insertText: { [weak self] text in self?.textDocumentProxy.insertText(text) },
            deleteBackward: { [weak self] in self?.textDocumentProxy.deleteBackward() },
            convertNow: { [weak self] in self?.performConvert(manual: true) },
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
        let work = DispatchWorkItem { [weak self] in self?.performConvert(manual: false) }
        autoWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func performConvert(manual: Bool) {
        if model.busy { return }

        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let trimmed = before.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            if manual { model.status = "Nothing to convert yet." }
            return
        }

        // Auto mode: only act when there's un-converted roman text, and never
        // reprocess text we just handled (prevents loops).
        let hasRoman = before.contains { $0.isASCII && $0.isLetter }
        if !manual {
            guard hasRoman, before != lastHandled else { return }
        }

        lastHandled = before
        model.busy = true
        if manual { model.status = "Converting…" }

        let source = model.inputLang.id
        let target = model.outputLang.id

        Task { [weak self] in
            let converted = await Transliterator.transliterate(before, from: source, to: target)
            await MainActor.run {
                guard let self else { return }
                if converted != before {
                    for _ in 0..<before.count { self.textDocumentProxy.deleteBackward() }
                    self.textDocumentProxy.insertText(converted)
                }
                self.lastHandled = converted      // don't reconvert our own output
                self.model.busy = false
                self.model.status = "Converted ✓"
            }
        }
    }
}
