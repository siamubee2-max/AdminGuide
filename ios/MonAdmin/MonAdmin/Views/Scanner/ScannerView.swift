import SwiftUI
import PhotosUI

struct ScannerView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme

    @State private var pickerItem: PhotosPickerItem?
    @State private var capturedImage: UIImage?
    @State private var isAnalyzing = false
    @State private var errorMessage: String?
    @State private var showCamera = false
    @State private var savedImagePath: String?

    private var lang: AppLanguage { environment.settings.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: L99Theme.Spacing.lg) {
                    instructionCard
                    if let capturedImage {
                        Image(uiImage: capturedImage)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: L99Theme.Radius.card, style: .continuous))
                    }
                    if isAnalyzing {
                        ProgressView(L10n.t("common.loading", language: lang))
                    }
                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(L99Theme.Colors.destructive)
                            .multilineTextAlignment(.center)
                    }
                    captureActions
                }
                .padding(L99Theme.Spacing.lg)
            }
            .background(L99Theme.Colors.background(colorScheme).ignoresSafeArea())
            .navigationTitle(L10n.t("scanner.title", language: lang))
            .fullScreenCover(isPresented: $showCamera) {
                DocumentCameraView { image in
                    capturedImage = image
                    savedImagePath = saveImage(image)
                    Task { await runAnalysis() }
                }
            }
            .onChange(of: pickerItem) { _, newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        capturedImage = image
                        savedImagePath = saveImage(image)
                        await runAnalysis()
                    }
                }
            }
        }
    }

    private var instructionCard: some View {
        Text(L10n.t("scanner.hint", language: lang))
            .l99Body(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(L99Theme.Spacing.lg)
            .l99GlassCard()
    }

    private var captureActions: some View {
        let lang = lang
        return VStack(spacing: L99Theme.Spacing.md) {
            L99PrimaryButton(
                title: L10n.t("scanner.camera", language: lang),
                systemImage: "camera.fill"
            ) {
                guard environment.usage.canScan(tier: environment.premium.tier) else {
                    environment.router.present(.premium)
                    return
                }
                showCamera = true
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label(L10n.t("scanner.gallery", language: lang), systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .buttonStyle(.bordered)
        }
    }

    private func runAnalysis() async {
        guard let capturedImage else { return }
        guard environment.usage.canScan(tier: environment.premium.tier) else {
            environment.router.present(.premium)
            return
        }
        isAnalyzing = true
        errorMessage = nil
        defer { isAnalyzing = false }
        do {
            let result = try await AIService.shared.analyze(image: capturedImage, language: lang)
            environment.usage.recordScan()
            environment.router.present(.analysis(result, imagePath: savedImagePath))
        } catch {
            errorMessage = "Impossible d'analyser le document."
        }
    }

    private func saveImage(_ image: UIImage) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("scan-\(UUID().uuidString).jpg")
        try? data.write(to: url)
        return url.path
    }
}
