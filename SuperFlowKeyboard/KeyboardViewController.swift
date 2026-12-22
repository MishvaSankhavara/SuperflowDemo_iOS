//
//  KeyboardViewController.swift
//  SuperFlowKeyboard
//
//  QWERTY transliteration keyboard. Type roman letters and each word converts
//  into the chosen script (offline ICU) when you press space or return. Pick
//  the script from the dropdown in the top bar.
//

import UIKit
import SwiftUI
import Combine

final class KeyboardViewController: UIInputViewController {

    private let model = KeyboardModel()
    private let voice = VoiceClient()
    private var hosting: UIHostingController<KeyboardRootView>?
    private var heightConstraint: NSLayoutConstraint?

    private var convertTask: Task<Void, Never>?
    private var generation = 0            // invalidates cancelled/superseded conversions
    private var captionTask: Task<Void, Never>?
    private var lastSpaceAt: Date?
    private var cancellables = Set<AnyCancellable>()

    override func viewDidLoad() {
        super.viewDidLoad()

        let actions = KeyboardActions(
            insert: { [weak self] text in self?.insert(text) },
            deleteBackward: { [weak self] in self?.deleteBackward() },
            returnKey: { [weak self] in self?.returnKey() },
            space: { [weak self] in self?.space() },
            mic: { [weak self] in self?.micTapped() },
            stop: { [weak self] in self?.stopTapped() },
            cancel: { [weak self] in self?.cancelTapped() },
            closeError: { [weak self] in self?.model.mode = .keyboard },
            nextKeyboard: needsInputModeSwitchKey ? { [weak self] in self?.advanceToNextInputMode() } : nil
        )

        let hc = UIHostingController(rootView: KeyboardRootView(model: model, actions: actions))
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
        hosting = hc

        // The app posts a Darwin notification when the mic state / transcript
        // changes; pull the result back and (for a finished transcript) convert
        // it into the field.
        voice.onStateChange = { [weak self] in self?.syncVoiceState() }

        // When the output language changes, convert whatever is already in the
        // field into the newly chosen script.
        model.$outputLang
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.convertField() }
            .store(in: &cancellables)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if heightConstraint == nil {
            let c = view.heightAnchor.constraint(equalToConstant: 264)
            c.priority = UILayoutPriority(999)
            c.isActive = true
            heightConstraint = c
        }
        updateAutoShift()
        // Returning from the app after dictating: pick up the finished transcript
        // (and reflect whether the mic session is still alive, so the next tap
        // records in-place without reopening the app).
        syncVoiceState()
        // Switching TO SuperFlow (e.g. after typing/dictating in English): convert
        // whatever is already in the field into the chosen script.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.convertField() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        voice.stopLevelPolling()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        updateAutoShift()
    }

    // MARK: - Typing

    private func insert(_ text: String) {
        textDocumentProxy.insertText(text)
        if model.shift == .on { model.shift = .off }
        updateAutoShift()
    }

    private func deleteBackward() {
        textDocumentProxy.deleteBackward()
        updateAutoShift()
    }

    /// Space; a quick double-space after a word types ". " like the iOS keyboard.
    private func space() {
        let now = Date()
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        if let last = lastSpaceAt, now.timeIntervalSince(last) < 0.35, before.hasSuffix(" "),
           let previous = before.dropLast().last, previous.isLetter || previous.isNumber {
            textDocumentProxy.deleteBackward()
            textDocumentProxy.insertText(". ")
            lastSpaceAt = nil
        } else {
            convertTrailingWord()
            textDocumentProxy.insertText(" ")
            lastSpaceAt = now
        }
        if model.layer == .numbers || model.layer == .symbols { model.layer = .letters }
        updateAutoShift()
    }

    /// Return: convert the current word, then insert a newline.
    private func returnKey() {
        convertTrailingWord()
        insert("\n")
    }

    /// Transliterates the word immediately before the cursor into the chosen
    /// script using the offline ICU transform (local, free, instant).
    private func convertTrailingWord() {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let word = String(before.reversed().prefix { !$0.isWhitespace }.reversed())
        let target = model.outputLang.id
        let needs = ScriptUtil.needsConversion(word, scriptFor: target)
        NSLog("[SuperFlow] convertTrailingWord before=%@ | word=%@ | target=%@ | needs=%@",
              before, word, target, needs ? "yes" : "no")
        guard !word.isEmpty, needs else { return }
        let converted = LocalTransliterator.transliterate(word, to: target)
        NSLog("[SuperFlow] convertTrailingWord converted=%@", converted)
        guard converted != word else { return }
        for _ in 0..<word.count { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(converted)
    }

    /// Converts the text ALREADY in the field (before the cursor) into the chosen
    /// script — used when the language changes or when switching to SuperFlow, so
    /// text typed elsewhere, or typed before the language was picked, gets
    /// transliterated. Only the not-yet-converted trailing run is touched, and the
    /// selected engine (Apple/Gemini, ICU fallback) does the work.
    private func convertField() {
        guard convertTask == nil else { return }       // don't stomp a running conversion
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let target = model.outputLang
        let tail = ScriptUtil.pendingTail(before, scriptFor: target.id)
        NSLog("[SuperFlow] convertField before=%@ | tail=%@ | target=%@", before, tail, target.id)
        guard !tail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              ScriptUtil.needsConversion(tail, scriptFor: target.id) else { return }

        generation += 1
        let gen = generation
        let engine = model.engine
        model.mode = .processing

        convertTask = Task { [weak self] in
            let out = await Transliterator.transliterate(tail, from: "en", to: target.id, engine: engine)
            guard let self, gen == self.generation else { return }
            self.convertTask = nil
            if out.text != tail {
                for _ in 0..<tail.count { self.textDocumentProxy.deleteBackward() }
                self.textDocumentProxy.insertText(out.text)
            }
            self.model.mode = .keyboard
            self.updateAutoShift()
            self.showCaption("\(target.nativeName) · \(out.used)")
            NSLog("[SuperFlow] convertField done (%d chars) via %@", tail.count, out.used)
        }
    }

    /// Capitalise the first letter of a sentence (honours the field's setting).
    private func updateAutoShift() {
        guard model.shift != .locked else { return }
        let type = textDocumentProxy.autocapitalizationType ?? .sentences
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let trimmed = before.trimmingCharacters(in: .whitespaces)
        let sentenceStart = trimmed.isEmpty || before.hasSuffix("\n")
            || (before.hasSuffix(" ") && [".", "!", "?"].contains(trimmed.last.map(String.init) ?? ""))
        switch type {
        case .allCharacters: model.shift = .on
        case .words:         model.shift = (before.isEmpty || before.last?.isWhitespace == true) ? .on : .off
        case .sentences:     model.shift = sentenceStart ? .on : .off
        default:             model.shift = .off
        }
    }

    // MARK: - Voice

    private func micTapped() {
        guard hasFullAccess else {
            model.mode = .error("Turn on “Allow Full Access” for SuperFlow in Settings › General › Keyboard › Keyboards › SuperFlow.")
            return
        }
        cancelConversion()
        voice.consumedID = voice.eventID          // ignore anything older than this tap
        model.level = 0
        if voice.isSessionAlive {
            model.mode = .listening
            voice.send(VoiceShared.cmdStart)
            startLevels()
            NSLog("[SuperFlow] mic: start (session alive)")
        } else {
            // Only the app may switch the mic on, and only in the foreground.
            model.mode = .connecting
            NSLog("[SuperFlow] mic: opening app to start the session")
            if !openContainingApp(VoiceShared.sessionURL) {
                model.mode = .error("Couldn't open SuperFlow. Open the SuperFlow app once to turn on the mic.")
            }
        }
    }

    private func stopTapped() {
        voice.send(VoiceShared.cmdStop)
        voice.stopLevelPolling()
        model.mode = .processing
    }

    private func cancelTapped() {
        voice.send(VoiceShared.cmdCancel)
        voice.stopLevelPolling()
        cancelConversion()
        model.mode = .keyboard
    }

    /// Mirrors the app's mic state and handles finished transcripts / errors.
    private func syncVoiceState() {
        guard hasFullAccess else { return }

        let id = voice.eventID
        if id > voice.consumedID {
            voice.consumedID = id
            // Only act on fresh events — never paste an old transcript into a new field.
            if voice.eventAge < 90 {
                if voice.eventKind == VoiceShared.State.done.rawValue {
                    deliver(voice.transcript)
                    return
                }
                if voice.eventKind == VoiceShared.State.error.rawValue {
                    voice.stopLevelPolling()
                    model.mode = .error(voice.errorMessage)
                    return
                }
            }
        }

        guard convertTask == nil else { return }    // busy converting; keep the spinner
        switch voice.state {
        case .listening where voice.isSessionAlive:
            model.mode = .listening
            startLevels()
        case .processing where voice.isSessionAlive:
            voice.stopLevelPolling()
            model.mode = .processing
        default:
            if model.mode == .listening || model.mode == .processing {
                voice.stopLevelPolling()
                model.mode = .keyboard
            }
        }
    }

    private func startLevels() {
        voice.startLevelPolling { [weak self] level in self?.model.level = level }
    }

    /// Transliterates the spoken text into the chosen script and inserts it.
    private func deliver(_ transcript: String) {
        voice.stopLevelPolling()
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { model.mode = .keyboard; return }

        generation += 1
        let gen = generation
        let target = model.outputLang
        let engine = model.engine
        model.mode = .processing

        convertTask = Task { [weak self] in
            let out = await Transliterator.transliterate(text, from: "en", to: target.id, engine: engine)
            guard let self, gen == self.generation else { return }
            self.convertTask = nil
            let before = self.textDocumentProxy.documentContextBeforeInput ?? ""
            if let last = before.last, !last.isWhitespace { self.textDocumentProxy.insertText(" ") }
            self.textDocumentProxy.insertText(out.text)
            self.model.mode = .keyboard
            self.updateAutoShift()
            self.showCaption("\(target.nativeName) · \(out.used)")
            NSLog("[SuperFlow] voice text inserted via \(out.used)")
        }
    }

    private func cancelConversion() {
        generation += 1
        convertTask?.cancel()
        convertTask = nil
    }

    private func showCaption(_ text: String) {
        captionTask?.cancel()
        model.caption = text
        captionTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            self?.model.caption = nil
        }
    }

    /// Opens the SuperFlow app from the keyboard (walks the responder chain to the
    /// UIApplication and calls open(_:options:completionHandler:) on it).
    private func openContainingApp(_ url: URL) -> Bool {
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        var responder: UIResponder? = self
        while let current = responder {
            if current.isKind(of: UIApplication.self), current.responds(to: selector) {
                typealias OpenURL = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
                let open = unsafeBitCast(current.method(for: selector), to: OpenURL.self)
                open(current, selector, url as NSURL, NSDictionary(), nil)
                return true
            }
            responder = current.next
        }
        return false
    }
}
