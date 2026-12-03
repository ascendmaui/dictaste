import ServiceManagement
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var appState: AppState
    @ObservedObject private var ambient = AmbientLight.shared
    @State private var soundsOn = FeedbackEngine.shared.soundsEnabled
    @State private var hapticsOn = FeedbackEngine.shared.hapticsEnabled
    @State private var lightAdaptive = AmbientLight.shared.lightAdaptive

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 12) {
                header
                usageMeter
                historySection
                controlsSection
                feelSection
                actionsSection
            }
            .padding(14)
        }
        .frame(width: 340)
        .frame(maxHeight: 560)
        .modifier(MenuScrollBounce())
        .background {
            if ambient.reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else {
                NativeGlass(
                    cornerRadius: 16,
                    tint: NSColor(DictasteTheme.lime).withAlphaComponent(0.14)
                )
            }
        }
        .task {
            await appState.usage.refreshFromServer()
        }
    }

    @ViewBuilder
    private var usageMeter: some View {
        let usage = appState.usage
        if usage.wordsLimit != nil || !CloudPolisher.licenseKey.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("AI polish")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                    Spacer()
                    Text(usage.meterLabel)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(usage.isAtLimit ? .orange : .secondary)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.08))
                        Capsule()
                            .fill(meterColor(usage.fraction))
                            .frame(width: max(4, geo.size.width * usage.fraction))
                            .shadow(color: meterColor(usage.fraction).opacity(0.45), radius: 4)
                    }
                }
                .frame(height: 6)
                if usage.isAtLimit {
                    Text("Free limit reached — upgrade to keep polishing, or keep dictating without polish.")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } else if usage.isNearLimit {
                    Text("Approaching today's free limit.")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
            .padding(12)
            .dictasteGlass(cornerRadius: 16, tint: DictasteTheme.lime, glow: DictasteTheme.lime.opacity(0.6), interactive: false)
        }
    }

    private func meterColor(_ fraction: Double) -> Color {
        if fraction >= 1 { return .orange }
        if fraction >= 0.8 { return Color.orange.opacity(0.85) }
        return DictasteTheme.lime
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(DictasteTheme.limeGradient)
                    .shadow(color: DictasteTheme.lime.opacity(0.55 * ambient.glowBoost), radius: 8)
                Image(systemName: "waveform.circle.fill")
                    .font(.title3)
                    .foregroundStyle(DictasteTheme.ink)
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text("Dictaste")
                    .font(.system(.headline, design: .rounded))
                Text("Speak it. Ship it.")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            statusChip
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if appState.history.isEmpty {
                Text("Hold fn 🌐, or tap left ⌥ to start and stop. Esc cancels.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Recent — click to copy")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(appState.history.prefix(8)) { record in
                    HistoryRow(record: record)
                }
            }
        }
        .padding(12)
        .dictasteGlass(cornerRadius: 16, tint: DictasteTheme.readyGreen, glow: DictasteTheme.readyGreen.opacity(0.4), interactive: false)
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("AI Polish", isOn: Binding(
                get: { appState.polishEnabled },
                set: {
                    appState.polishEnabled = $0
                    FeedbackEngine.shared.toggle()
                }
            ))
            .toggleStyle(.switch)
            Text(polishStatusLine)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Toggle("Tap left ⌥ to start/stop", isOn: Binding(
                get: { appState.optionTapEnabled },
                set: {
                    appState.optionTapEnabled = $0
                    FeedbackEngine.shared.toggle()
                }
            ))
            .toggleStyle(.switch)

            Toggle("Start at login & auto-restart", isOn: Binding(
                get: { appState.agentEnabled },
                set: {
                    appState.setAgentEnabled($0)
                    FeedbackEngine.shared.toggle()
                }
            ))
            .toggleStyle(.switch)
        }
        .padding(12)
        .dictasteGlass(cornerRadius: 16, tint: Color.white, glow: Color.white.opacity(0.2), interactive: false)
    }

    private var feelSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Feel")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Toggle("Light sounds", isOn: $soundsOn)
                .toggleStyle(.switch)
                .onChange(of: soundsOn) { value in
                    FeedbackEngine.shared.soundsEnabled = value
                    if value { FeedbackEngine.shared.tap() }
                }
            Toggle("Trackpad haptics", isOn: $hapticsOn)
                .toggleStyle(.switch)
                .onChange(of: hapticsOn) { value in
                    FeedbackEngine.shared.hapticsEnabled = value
                    if value { FeedbackEngine.shared.tap() }
                }
            Toggle("Light sensitivity", isOn: $lightAdaptive)
                .toggleStyle(.switch)
                .onChange(of: lightAdaptive) { value in
                    AmbientLight.shared.lightAdaptive = value
                    FeedbackEngine.shared.toggle()
                }
            Text("HUD glow follows display brightness. Reduce Transparency in System Settings flattens glass.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .dictasteGlass(cornerRadius: 16, tint: DictasteTheme.readBlue, glow: DictasteTheme.readBlue.opacity(0.35), interactive: false)
    }

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            menuRow("Highlight-to-speak selection", system: "speaker.wave.2.fill") {
                appState.startFlowReadFromSelection()
            }
            Text("Highlight text → tap Read · Space pause · Esc stop")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.leading, 6)
                .padding(.bottom, 4)
            if appState.phase == .reading {
                menuRow("Stop reading", system: "stop.fill") {
                    appState.stopFlowRead()
                }
            }
            menuRow("Account & Settings…", system: "person.crop.circle") {
                appState.showAccount()
            }
            menuRow("Clone my voice…", system: "waveform.badge.mic") {
                appState.showAccount()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    NotificationCenter.default.post(name: .dictasteOpenVoiceClone, object: nil)
                }
            }
            menuRow("Custom Vocabulary…", system: "text.badge.plus") {
                appState.showVocabulary()
            }
            menuRow("Permissions Setup…", system: "lock.shield") {
                appState.showOnboarding()
            }
            menuRow("Check for Updates…", system: "arrow.triangle.2.circlepath") {
                AppUpdater.shared.checkForUpdates()
            }
            menuRow("Quit Dictaste", system: "xmark.circle") {
                NSApp.terminate(nil)
            }
        }
        .padding(8)
        .dictasteGlass(cornerRadius: 16, tint: Color.white, glow: Color.white.opacity(0.15), interactive: false)
    }

    private func menuRow(_ title: String, system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: system)
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 18)
                    .foregroundStyle(DictasteTheme.lime)
                Text(title)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowPressStyle())
    }

    private var polishStatusLine: String {
        if appState.usage.isAtLimit {
            return "Polish paused — free word limit reached. Upgrade in Account."
        }
        if appState.polisher.isAvailable {
            return "Using Apple Intelligence (on-device, unlimited)."
        }
        if !CloudPolisher.licenseKey.isEmpty, CloudPolisher.preferManagedPro {
            return "Using managed polish (free 2,000 words/day or Pro)."
        }
        if let byoLabel = CloudPolisher.activeBYOProviderLabel {
            return "Using \(byoLabel)."
        }
        if let reason = appState.polisher.unavailabilityReason {
            return "\(reason). Add a free license key in Account."
        }
        return "Sign up free for 2,000 words/day of AI polish, or use Apple Intelligence."
    }

    private var statusChip: some View {
        let (label, color): (String, Color) = {
            if !appState.permissions.allGranted { return ("Setup needed", .orange) }
            if !appState.modelReady { return ("Preparing…", .orange) }
            if appState.usage.isAtLimit { return ("Limit", .orange) }
            switch appState.phase {
            case .recording: return ("Recording", DictasteTheme.recRed)
            case .transcribing, .polishing: return ("Working…", DictasteTheme.readBlue)
            default: return ("Ready", DictasteTheme.lime)
            }
        }()
        return Text(label)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.18), in: Capsule())
            .overlay(Capsule().strokeBorder(color.opacity(0.35), lineWidth: 0.8))
            .foregroundStyle(color)
            .shadow(color: color.opacity(0.35), radius: 6)
    }
}

private struct MenuScrollBounce: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 14.0, *) {
            content.scrollBounceBehavior(.basedOnSize)
        } else {
            content
        }
    }
}

private struct MenuRowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(configuration.isPressed ? Color.primary.opacity(0.10) : Color.clear)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(DictasteTheme.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { FeedbackEngine.shared.tap() }
            }
    }
}

private struct HistoryRow: View {
    let record: DictationRecord
    @State private var hovering = false
    @State private var copied = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(record.text, forType: .string)
            copied = true
            FeedbackEngine.shared.confirm()
            Task {
                try? await Task.sleep(for: .seconds(1))
                copied = false
            }
        } label: {
            HStack {
                Text(record.text)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .font(.system(size: 12, design: .rounded))
                Spacer()
                if copied {
                    Image(systemName: "checkmark")
                        .font(.caption2)
                        .foregroundStyle(DictasteTheme.lime)
                } else if hovering {
                    Image(systemName: "doc.on.doc")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(hovering ? Color.primary.opacity(0.08) : .clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(hovering ? DictasteTheme.lime.opacity(0.35) : .clear, lineWidth: 0.8)
            )
            .scaleEffect(hovering ? 1.01 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(DictasteTheme.press, value: hovering)
        .animation(DictasteTheme.snappy, value: copied)
    }
}
