//
//  ContentView.swift
//  SuperFlowVoiceTyping
//
//  Setup + home screen. Speech-to-text is Apple on-device; translation is
//  Google Cloud Translation (Apple's on-device translation lacks Gujarati).
//  Because iOS keyboards can't use the microphone, dictation happens HERE; the
//  keyboard hands off to this screen and pastes the result back.
//

import SwiftUI
import Speech
import AVFoundation

struct ContentView: View {
    /// Opens the in-app dictation screen for the chosen languages.
    let openDictation: (SFLanguage, SFLanguage) -> Void

    @State private var permissionGranted: Bool?
    @State private var inputLang  = LanguageCatalog.language(for: AppConfig.inputLanguageID)
    @State private var outputLang = LanguageCatalog.language(for: AppConfig.outputLanguageID)

    @State private var testStatus: String = "Not tested yet"
    @State private var testOutput: String = ""
    @State private var testing = false

    private var speechLanguages: [SFLanguage] {
        let supported = SFSpeechRecognizer.supportedLocales().map { $0.identifier }
        let filtered = LanguageCatalog.all.filter { supported.contains($0.speechLocale) }
        return filtered.isEmpty ? LanguageCatalog.all : filtered
    }

    private let sampleText = "नमस्ते, आप कैसे हैं?"

    var body: some View {
        NavigationStack {
            Form {
                header

                Section {
                    Button {
                        openDictation(inputLang, outputLang)
                    } label: {
                        Label("Dictate now", systemImage: "mic.fill")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("1 · Permissions") {
                    HStack {
                        Label("Microphone & Speech", systemImage: "mic.fill")
                        Spacer()
                        permissionBadge
                    }
                    Button("Grant access") { Task { permissionGranted = await Permissions.ensureGranted() } }
                }

                Section("2 · Languages") {
                    Picker("I speak", selection: $inputLang) {
                        ForEach(speechLanguages) { lang in
                            Text("\(lang.displayName) · \(lang.nativeName)").tag(lang)
                        }
                    }
                    Picker("Convert to", selection: $outputLang) {
                        ForEach(LanguageCatalog.all) { lang in
                            Text("\(lang.displayName) · \(lang.nativeName)").tag(lang)
                        }
                    }
                    .onChange(of: inputLang)  { _, new in AppConfig.inputLanguageID = new.id }
                    .onChange(of: outputLang) { _, new in AppConfig.outputLanguageID = new.id }
                }

                Section("3 · Test translation (Google)") {
                    Text("Translates “\(sampleText)” → \(outputLang.displayName).")
                        .font(.footnote).foregroundStyle(.secondary)
                    HStack {
                        Text("Status"); Spacer()
                        Text(testStatus).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                    }
                    if !testOutput.isEmpty { Text(testOutput).font(.title3) }
                    Button(testing ? "Testing…" : "Run test") { runTest() }.disabled(testing)
                }

                Section("4 · Keyboard (optional)") {
                    Text("Enable the SuperFlow keyboard to trigger dictation from any app: Settings › General › Keyboard › Keyboards › Add SuperFlow, then turn on **Allow Full Access**.")
                        .font(.callout)
                    Text("In an app: long-press 🌐 → SuperFlow → tap **Dictate** → it opens here, you speak, then tap “‹ Back” and **Paste result**. (iOS doesn’t allow keyboards to use the mic directly, so dictation runs in the app.)")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            }
            .navigationTitle("SuperFlow")
            .task { permissionGranted = Permissions.isGranted() }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Image(systemName: "waveform.circle.fill").font(.system(size: 54)).foregroundStyle(.tint)
            Text("Speak any language.\nType it in another.")
                .multilineTextAlignment(.center).font(.title3.weight(.semibold))
        }
        .frame(maxWidth: .infinity).listRowBackground(Color.clear)
    }

    @ViewBuilder private var permissionBadge: some View {
        switch permissionGranted {
        case .some(true):  Label("Granted", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .some(false): Label("Denied", systemImage: "xmark.circle.fill").foregroundStyle(.red)
        case nil:          Text("Unknown").foregroundStyle(.secondary)
        }
    }

    private func runTest() {
        testing = true; testOutput = ""; testStatus = "Calling Google…"
        Task {
            do {
                testOutput = try await GoogleTranslator.translate(sampleText, from: "hi", to: outputLang.id)
                testStatus = "Success ✓"
            } catch {
                testStatus = error.localizedDescription
            }
            testing = false
        }
    }
}

#Preview {
    ContentView(openDictation: { _, _ in })
}
