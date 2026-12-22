//
//  VoiceSessionView.swift
//  SuperFlowVoiceTyping
//
//  Shown when the keyboard opens the app to switch the mic on. Tells the user
//  to go back to their app — the mic keeps running in the background.
//

import SwiftUI

struct VoiceSessionView: View {
    @ObservedObject var service: VoiceSessionService
    let onClose: () -> Void

    @State private var pulse = false
    private let brand = Color(red: 0.36, green: 0.36, blue: 0.91)

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            ZStack {
                Circle().fill(brand.opacity(0.15))
                    .frame(width: 170, height: 170)
                    .scaleEffect(pulse ? 1.08 : 0.92)
                Circle().fill(service.lastError != nil && !service.isActive ? Color.orange : brand)
                    .frame(width: 110, height: 110)
                Image(systemName: icon)
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .animation(.easeInOut(duration: 1).repeatForever(autoreverses: true), value: pulse)
            .onAppear { pulse = true }

            Text(title)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            if service.isActive {
                Label("Tap ◀ at the top-left, or swipe right along the bottom edge, to go back.",
                      systemImage: "arrow.uturn.backward")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(brand)
                    .padding(12)
                    .background(brand.opacity(0.1), in: .rect(cornerRadius: 12))
                    .padding(.horizontal, 24)
            }
            Spacer()
            if service.isActive {
                Button(role: .destructive) {
                    service.endSession()
                    onClose()
                } label: {
                    Text("Turn off SuperFlow mic").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .padding(.horizontal, 24)
            }
            Button(action: onClose) {
                Text("Close").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(brand)
            .controlSize(.large)
            .padding(.horizontal, 24)
        }
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    private var icon: String {
        if service.isActive { return "waveform" }
        return service.lastError != nil ? "exclamationmark" : "mic.fill"
    }

    private var title: String {
        if service.isActive { return service.state == .listening ? "SuperFlow is listening" : "SuperFlow mic is on" }
        return service.lastError != nil ? "Mic couldn't start" : "Starting the mic…"
    }

    private var message: String {
        if service.isActive {
            return "Go back to your app and keep talking — your words appear through the SuperFlow keyboard."
        }
        return service.lastError ?? "One moment…"
    }
}
