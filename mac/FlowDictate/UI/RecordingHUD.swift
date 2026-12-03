import AppKit
import SwiftUI

/// Floating bottom-center HUD. Idle = compact green-glow pill; click expands a control island.
/// Non-activating so the target app keeps keyboard focus (except idle/reader clicks).
@MainActor
final class HUDController {
    private var panel: NSPanel?
    private unowned var appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    func show() {
        if panel == nil {
            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 96, height: 52),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .statusBar
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.ignoresMouseEvents = false
            panel.isReleasedWhenClosed = false
            panel.appearance = NSAppearance(named: .darkAqua)
            let hosting = ClearHostingView(rootView: HUDView(appState: appState))
            hosting.wantsLayer = true
            hosting.layer?.isOpaque = false
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            panel.contentView = hosting
            self.panel = panel
        }
        relayout()
        panel?.orderFrontRegardless()
    }

    func setInteractive(_ on: Bool) {
        panel?.ignoresMouseEvents = !on
    }

    func hide() {
        panel?.orderOut(nil)
    }

    func relayout() {
        guard let panel else { return }
        panel.contentView?.layoutSubtreeIfNeeded()
        var size = panel.contentView?.fittingSize ?? panel.frame.size
        size.width = max(72, min(size.width, 560))
        size.height = max(40, min(size.height, 280))
        panel.setContentSize(size)
        position()
        switch appState.phase {
        case .idle, .reading:
            panel.ignoresMouseEvents = false
        default:
            panel.ignoresMouseEvents = true
        }
    }

    private func position() {
        guard let panel, let screen = NSScreen.main else { return }
        let frame = screen.visibleFrame
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(
            x: frame.midX - size.width / 2,
            y: frame.minY + 14
        ))
    }
}

struct HUDView: View {
    @ObservedObject var appState: AppState
    @ObservedObject private var reader: FlowReader
    @ObservedObject private var ambient = AmbientLight.shared

    init(appState: AppState) {
        self.appState = appState
        self._reader = ObservedObject(wrappedValue: appState.flowReader)
    }

    private var isExpanded: Bool {
        switch appState.phase {
        case .idle: return appState.controlIslandExpanded
        default: return true
        }
    }

    private var isReading: Bool { appState.phase == .reading }

    private var accentGlow: Color {
        switch appState.phase {
        case .recording: return DictasteTheme.recRed
        case .transcribing: return Color.white.opacity(0.55)
        case .polishing, .inserting: return DictasteTheme.readyGreen
        case .reading: return DictasteTheme.readBlue
        case .error: return .orange
        case .idle: return DictasteTheme.lime
        }
    }

    private var helpText: String {
        switch appState.phase {
        case .reading:
            return "Space play/pause · Esc cancel"
        case .recording:
            return appState.triggerSource == .toggleTap
                ? "Tap ⌥ to stop · Esc cancels"
                : "Release fn to stop · Esc cancels"
        case .transcribing:
            return "Transcribing…"
        case .polishing:
            return "AI polishing…"
        case .inserting:
            return "Inserted"
        case .error:
            return "Try again"
        case .idle:
            return appState.controlIslandExpanded ? "Click to minimize" : "Hold fn 🌐 · click to expand"
        }
    }

    var body: some View {
        Group {
            if isReading {
                readerBar
                    .transition(islandTransition)
            } else if appState.phase == .idle && appState.controlIslandExpanded {
                controlIsland
                    .transition(islandTransition)
            } else if isExpanded {
                expandedBar
                    .transition(islandTransition)
            } else {
                miniPill
                    .transition(
                        .asymmetric(
                            insertion: .scale(scale: 1.35, anchor: .bottom).combined(with: .opacity),
                            removal: .scale(scale: 0.6, anchor: .bottom).combined(with: .opacity)
                        )
                    )
            }
        }
        .animation(DictasteTheme.island, value: isExpanded)
        .animation(DictasteTheme.snappy, value: appState.phase)
        .animation(DictasteTheme.island, value: appState.controlIslandExpanded)
        .padding(10)
        .opacity(ambient.surfaceOpacity)
        .onChange(of: appState.phase) { _ in appState.hudRelayout() }
        .onChange(of: appState.controlIslandExpanded) { _ in appState.hudRelayout() }
        .modifier(HUDSensory(phase: appState.phase))
    }

    private var islandTransition: AnyTransition {
        .asymmetric(
            insertion: .scale(scale: 0.55, anchor: .bottom).combined(with: .opacity),
            removal: .scale(scale: 0.55, anchor: .bottom).combined(with: .opacity)
        )
    }

    // MARK: - Mini idle pill

    private var miniPill: some View {
        Button {
            appState.toggleControlIsland()
        } label: {
            HStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(DictasteTheme.lime.opacity(0.35 * ambient.glowBoost))
                        .frame(width: 14, height: 14)
                        .blur(radius: 3)
                    Circle()
                        .fill(DictasteTheme.limeGradient)
                        .frame(width: 8, height: 8)
                        .shadow(color: DictasteTheme.lime.opacity(0.9 * ambient.glowBoost), radius: 4)
                }
                Image(systemName: "waveform")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DictasteTheme.lime.opacity(0.95))
                    .symbolRenderingMode(.hierarchical)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .dictasteGlassCapsule(tint: DictasteTheme.lime, glow: DictasteTheme.lime)
        }
        .buttonStyle(.plain)
        .modifier(IdleGreenPulse())
        .help("Dictaste — click to expand, hold fn to dictate")
        .onHover { hovering in
            if hovering { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
        }
        .accessibilityLabel("Dictaste ready. Click to expand.")
    }

    // MARK: - Click-expanded control island

    private var controlIsland: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(DictasteTheme.limeGradient)
                        .shadow(color: DictasteTheme.lime.opacity(0.5 * ambient.glowBoost), radius: 8)
                    Image(systemName: "waveform")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DictasteTheme.ink)
                }
                .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Dictaste")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Hold fn 🌐 to dictate")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer(minLength: 8)
                Text(appState.modelReady ? "Ready" : "Preparing")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(appState.modelReady ? DictasteTheme.lime : .orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill((appState.modelReady ? DictasteTheme.lime : Color.orange).opacity(0.16)))
            }

            HStack(spacing: 8) {
                islandChip(title: "Read", system: "speaker.wave.2.fill") {
                    appState.collapseControlIsland()
                    appState.startFlowReadFromSelection()
                }
                islandChip(
                    title: "Polish",
                    system: "sparkles",
                    lit: appState.polishEnabled
                ) {
                    appState.polishEnabled.toggle()
                    FeedbackEngine.shared.toggle()
                }
                islandChip(title: "Setup", system: "gearshape.fill") {
                    appState.collapseControlIsland()
                    appState.showAccount()
                }
                islandChip(title: "Min", system: "minus") {
                    appState.collapseControlIsland()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 428)
        .dictasteGlass(cornerRadius: 26, tint: DictasteTheme.lime, glow: DictasteTheme.lime)
        .onTapGesture(count: 2) {
            appState.collapseControlIsland()
        }
    }

    private func islandChip(title: String, system: String, lit: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: system)
                    .font(.system(size: 10, weight: .bold))
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(lit ? DictasteTheme.ink : .white.opacity(0.92))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background {
                Capsule(style: .continuous)
                    .fill(lit ? DictasteTheme.lime.opacity(0.92) : Color.white.opacity(0.10))
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(lit ? 0.0 : 0.22), lineWidth: 0.8)
                    }
                    .shadow(color: lit ? DictasteTheme.lime.opacity(0.45) : .clear, radius: 6)
            }
        }
        .buttonStyle(PressableRowStyle())
    }

    // MARK: - Flow Read bar

    private var readerBar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Button {
                    FeedbackEngine.shared.tap()
                    switch reader.state {
                    case .playing: reader.pause()
                    case .paused: reader.resume()
                    case .loading: break
                    default: reader.speak(reader.text)
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(DictasteTheme.readGradient)
                            .frame(width: 32, height: 32)
                            .shadow(color: DictasteTheme.readBlue.opacity(0.5 * ambient.glowBoost), radius: 8)
                        if case .loading = reader.state {
                            ProgressView().controlSize(.mini).tint(.white)
                        } else {
                            Image(systemName: reader.state == .playing ? "pause.fill" : "play.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .offset(x: reader.state == .playing ? 0 : 1)
                        }
                    }
                    .scaleEffect(1)
                }
                .buttonStyle(PressableRowStyle())

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(reader.activeVoiceName.isEmpty ? "Highlight-to-speak" : reader.activeVoiceName)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.95))
                        Spacer()
                        Text(String(format: "%.1f×", reader.rate))
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.1))
                            Capsule()
                                .fill(DictasteTheme.readGradient)
                                .frame(width: max(4, geo.size.width * reader.progress))
                                .shadow(color: DictasteTheme.readBlue.opacity(0.5), radius: 3)
                        }
                    }
                    .frame(height: 4)
                    Text(reader.text)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: 300, alignment: .leading)

                GlassIconButton(systemName: "xmark", tint: Color(white: 0.42), size: 28) {
                    appState.stopFlowRead()
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(width: 420)
            .dictasteGlass(cornerRadius: 22, tint: DictasteTheme.readBlue, glow: DictasteTheme.readBlue)

            Text(helpText)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .shadow(color: .black.opacity(0.55), radius: 4, y: 1)
        }
    }

    // MARK: - Expanded active bar

    private var expandedBar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                leadingIcon
                    .frame(width: 32, height: 32)
                content
                    .frame(width: 300, height: 32, alignment: .leading)
            }
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.96))
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(width: 370)
            .dictasteGlass(cornerRadius: 22, tint: accentGlow, glow: accentGlow, interactive: false)

            Text(helpText)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .shadow(color: .black.opacity(0.55), radius: 4, y: 1)
        }
    }

    @ViewBuilder
    private var leadingIcon: some View {
        switch appState.phase {
        case .idle, .reading:
            EmptyView()
        case .recording:
            MicOrbView(level: appState.currentLevel)
        case .transcribing:
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                ProgressView().controlSize(.mini)
            }
        case .polishing:
            ZStack {
                Circle()
                    .fill(DictasteTheme.readyGradient)
                    .shadow(color: DictasteTheme.readyGreen.opacity(0.4), radius: 6)
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .modifier(BounceIfAvailable(trigger: true))
        case .inserting:
            ZStack {
                Circle()
                    .fill(DictasteTheme.readyGradient)
                    .shadow(color: DictasteTheme.readyGreen.opacity(0.35), radius: 6)
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
            }
            .modifier(BounceIfAvailable(trigger: true))
        case .error:
            ZStack {
                Circle().fill(Color.orange.opacity(0.9))
                Image(systemName: "exclamationmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch appState.phase {
        case .idle, .reading:
            EmptyView()
        case .recording:
            HStack(spacing: 8) {
                WaveformView(levels: appState.levelHistory, live: true)
                if appState.volatileText.isEmpty {
                    Text("Listening…")
                        .foregroundStyle(.white.opacity(0.4))
                        .transition(.opacity)
                } else {
                    FlowingTranscriptView(text: appState.volatileText, width: 220)
                }
            }
        case .transcribing:
            if appState.volatileText.isEmpty {
                Text("Transcribing…").foregroundStyle(.white.opacity(0.4))
            } else {
                FlowingTranscriptView(text: appState.volatileText, width: 300)
                    .opacity(0.78)
            }
        case .polishing:
            VStack(alignment: .leading, spacing: 4) {
                Text("AI polishing…")
                    .fontWeight(.semibold)
                    .foregroundStyle(DictasteTheme.readyGradient)
                PolishProgressBar()
            }
        case .inserting:
            FlowingTranscriptView(text: appState.volatileText, width: 300)
        case .error(let message):
            Text(message)
                .lineLimit(1)
                .foregroundStyle(.white.opacity(0.78))
        }
    }
}

private struct HUDSensory: ViewModifier {
    var phase: AppState.Phase
    func body(content: Content) -> some View {
        if #available(macOS 14.0, *) {
            content.sensoryFeedback(.impact(flexibility: .solid, intensity: 0.7), trigger: phase)
        } else {
            content
        }
    }
}

private struct BounceIfAvailable: ViewModifier {
    var trigger: Bool
    func body(content: Content) -> some View {
        if #available(macOS 14.0, *) {
            content.symbolEffect(.bounce, value: trigger)
        } else {
            content
        }
    }
}

private struct PressableRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .brightness(configuration.isPressed ? 0.08 : 0)
            .animation(DictasteTheme.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { FeedbackEngine.shared.tap() }
            }
    }
}

private struct IdleGreenPulse: ViewModifier {
    @State private var pulse = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(pulse ? 1.04 : 1.0)
            .opacity(pulse ? 1.0 : 0.92)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
    }
}

struct MicOrbView: View {
    var level: Float

    var body: some View {
        ZStack {
            Circle()
                .stroke(DictasteTheme.recordGradient.opacity(0.55), lineWidth: 1.5)
                .scaleEffect(1 + CGFloat(level) * 0.45)
                .opacity(0.85 - Double(level) * 0.55)
            Circle()
                .fill(DictasteTheme.recordGradient)
                .scaleEffect(1 + CGFloat(level) * 0.1)
                .shadow(color: DictasteTheme.recRed.opacity(0.4 + Double(level) * 0.4),
                        radius: 5 + CGFloat(level) * 8)
            Image(systemName: "mic.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .modifier(MicPulse(active: true))
        }
        .animation(.spring(response: 0.2, dampingFraction: 0.65), value: level)
    }
}

private struct MicPulse: ViewModifier {
    var active: Bool
    func body(content: Content) -> some View {
        if #available(macOS 14.0, *) {
            content.symbolEffect(.variableColor.iterative, isActive: active)
        } else {
            content
        }
    }
}

struct WaveformView: View {
    var levels: [Float]
    var live: Bool = false
    private let barCount = 12

    var body: some View {
        HStack(spacing: 1.5) {
            ForEach(0..<barCount, id: \.self) { index in
                Capsule()
                    .fill(live ? AnyShapeStyle(DictasteTheme.recordGradient) : AnyShapeStyle(DictasteTheme.readyGradient))
                    .frame(width: 2.5, height: max(3, CGFloat(value(at: index)) * 22))
                    .opacity(0.45 + 0.55 * Double(index) / Double(barCount))
            }
        }
        .frame(height: 22)
        .animation(.spring(response: 0.2, dampingFraction: 0.72), value: levels)
    }

    private func value(at index: Int) -> Float {
        let recent = levels.suffix(barCount)
        let offset = index - (barCount - recent.count)
        guard offset >= 0 else { return 0.08 }
        return max(0.08, Array(recent)[offset])
    }
}

struct PolishProgressBar: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule()
                    .fill(DictasteTheme.readyGradient)
                    .frame(width: geo.size.width * 0.4)
                    .offset(x: phase * (geo.size.width * 0.6))
                    .shadow(color: DictasteTheme.readyGreen.opacity(0.45), radius: 4)
            }
        }
        .frame(height: 3)
        .clipShape(Capsule())
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                phase = 1
            }
        }
    }
}

struct FlowingTranscriptView: View {
    var text: String
    var width: CGFloat

    private let fadeWidth: CGFloat = 14

    private var words: [String] {
        text.split(separator: " ").map(String.init)
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                Text(word)
                    .tracking(0.1)
                    .opacity(index == words.count - 1 ? 1 : 0.68)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
        }
        .padding(.leading, fadeWidth)
        .frame(minWidth: width, alignment: .leading)
        .fixedSize(horizontal: true, vertical: false)
        .frame(width: width, alignment: .trailing)
        .clipped()
        .mask {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: fadeWidth / max(width, 1)),
                    .init(color: .black, location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: words)
    }
}
