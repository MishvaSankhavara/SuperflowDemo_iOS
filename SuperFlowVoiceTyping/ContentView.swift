//
//  ContentView.swift
//  SuperFlowVoiceTyping
//
//  Home screen. The app is just a host for the SuperFlow keyboard: it grants the
//  mic/speech permissions and keeps a background mic session alive (iOS forbids
//  keyboards from recording). Only two things live here: Permissions, and the
//  SuperFlow keyboard setup.
//

import SwiftUI

struct ContentView: View {
    /// Kept for the app's dictation deep-link wiring; the home screen no longer
    /// shows an in-app dictation button.
    let openDictation: (SFLanguage, SFLanguage) -> Void

    @ObservedObject private var voice = VoiceSessionService.shared
    @State private var permissionGranted: Bool?

    var body: some View {
        NavigationStack {
            Form {
                header

                Section("1 · Permissions") {
                    HStack {
                        Label("Microphone & Speech", systemImage: "mic.fill")
                        Spacer()
                        permissionBadge
                    }
                    Button("Grant access") { Task { permissionGranted = await Permissions.ensureGranted() } }
                }

                Section("2 · SuperFlow keyboard") {
                    Text("Add it: Settings › General › Keyboard › Keyboards › Add SuperFlow, then turn on **Allow Full Access**.")
                        .font(.callout)
                    Text("In any app, tap the purple 🎤 on the SuperFlow keyboard and speak. The first time, SuperFlow opens once to switch the mic on — after that it listens in the background, so later taps stay in the keyboard.")
                        .font(.footnote).foregroundStyle(.secondary)
                    HStack {
                        Label(voice.isActive ? "Keyboard mic is on" : "Keyboard mic is off",
                              systemImage: voice.isActive ? "mic.fill" : "mic.slash")
                        Spacer()
                        Button(voice.isActive ? "Turn off" : "Turn on") {
                            if voice.isActive { voice.endSession() }
                            else { Task { await voice.activate(startListening: false) } }
                        }
                    }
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
}

#Preview {
    ContentView(openDictation: { _, _ in })
}
