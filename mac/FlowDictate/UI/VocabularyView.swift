import SwiftUI

/// Lets John fix words the speech engine reliably mishears (e.g. "cloud code"
/// → "Claude Code"). Apple's on-device transcriber has no vocabulary-hinting
/// API, so this is a plain text-replacement list applied after transcription.
struct VocabularyView: View {
    @State private var text = VocabularyCorrector.rulesText
    @State private var saved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Custom Vocabulary")
                    .font(.system(.title2, design: .rounded).bold())
                Text("One correction per line: mishear => correct. Only add words the engine consistently gets wrong — common words are risky to auto-replace.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .dictasteGlass(cornerRadius: 16, tint: Color.white, glow: Color.white.opacity(0.15), interactive: false)

            HStack {
                Button("Reset to Default") {
                    FeedbackEngine.shared.tap()
                    text = VocabularyCorrector.defaultRulesText
                }
                .dictasteGlassButton()
                Spacer()
                if saved {
                    Text("Saved")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DictasteTheme.lime)
                        .transition(.opacity.combined(with: .scale))
                }
                Button("Save") {
                    VocabularyCorrector.rulesText = text
                    saved = true
                    FeedbackEngine.shared.confirm()
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        saved = false
                    }
                }
                .dictasteProminentButton()
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(minWidth: 400, minHeight: 320)
        .animation(DictasteTheme.snappy, value: saved)
    }
}
