import SwiftUI
import Speech

struct VocalView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    @State private var transcript = ""
    @State private var response = ""
    @State private var isListening = false
    @State private var speechAuth = false
    @State private var speechRecognizer = VocalSpeechRecognizer()

    var body: some View {
        VStack(spacing: InkTheme.Spacing.lg) {
            Text(L10n.t("voice.title", language: environment.settings.language))
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))

            Text(response.isEmpty ? "Appuyez sur le micro et parlez." : response)
                .multilineTextAlignment(.center)
                .font(.system(size: 20))
                .foregroundStyle(InkTheme.Colors.foreground(colorScheme))
                .padding(InkTheme.Spacing.lg)
                .frame(maxWidth: .infinity)
                .inkCard()

            if !transcript.isEmpty {
                Text("« \(transcript) »")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button {
                Task { await toggleListening() }
            } label: {
                Image(systemName: isListening ? "stop.circle.fill" : "mic.circle.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(isListening ? Color(hex: 0xDC2626) : InkTheme.Colors.accent)
            }
            .frame(minWidth: 88, minHeight: 88)
            .accessibilityLabel(isListening ? "Arrêter" : "Parler")
        }
        .padding(InkTheme.Spacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(InkTheme.Colors.paper(colorScheme).ignoresSafeArea())
        .navigationTitle(L10n.t("voice.title", language: environment.settings.language))
        .task { await requestSpeechAuth() }
        .onDisappear { speechRecognizer.stop() }
    }

    private func requestSpeechAuth() async {
        let status = await Self.requestSpeechStatus()
        speechAuth = status == .authorized
    }

    // MUST stay `nonisolated`. VocalView is @MainActor, so a closure written
    // inside a main-actor method inherits @MainActor isolation. SFSpeechRecognizer
    // .requestAuthorization is a legacy API that invokes its handler on a TCC
    // background queue without hopping to the main actor — entering a
    // @MainActor closure off-main trips the runtime executor assertion
    // (EXC_BREAKPOINT). Declaring this helper nonisolated makes the handler
    // closure nonisolated, so it can safely run on any thread.
    nonisolated private static func requestSpeechStatus() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { (cont: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
        }
    }

    private func toggleListening() async {
        guard speechAuth else {
            response = "Autorisez la reconnaissance vocale dans Réglages."
            return
        }
        if isListening {
            isListening = false
            speechRecognizer.stop()
            processTranscript()
            return
        }
        isListening = true
        transcript = ""
        response = "Écoute en cours…"
        do {
            try speechRecognizer.start { partial in
                transcript = partial
            }
        } catch {
            isListening = false
            response = "Reconnaissance vocale indisponible sur cet appareil."
        }
    }

    private func processTranscript() {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            response = "Je n'ai rien entendu. Réessayez."
            return
        }
        let result = AIService.shared.processVoiceCommand(
            transcription: trimmed,
            documentsCount: environment.documents.documents.count,
            language: environment.settings.language
        )
        response = result.response
        environment.history.log(.voiceQuery, title: "Commande vocale", description: trimmed)
        switch result.navigation {
        case .openScanner:
            environment.router.selectedTab = .scanner
            environment.router.dismissSheet()
        case .openLastDocument:
            if let first = environment.documents.documents.first {
                environment.router.present(.result(first))
            }
        case nil:
            break
        }
    }
}
