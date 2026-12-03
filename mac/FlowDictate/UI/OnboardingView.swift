import SwiftUI
import AppKit

/// First-run setup. From a DMG we only ask to install.
/// After that: Microphone + Accessibility. Optional keyboard is tucked away.
struct OnboardingView: View {
    @ObservedObject var appState: AppState
    private let refresh = Timer.publish(every: 0.6, on: .main, in: .common).autoconnect()

    @State private var installing = false
    @State private var installError = false
    @State private var didAutoInstall = false
    @State private var showKeyboard = false
    @State private var closing = false

    private let lime = DictasteTheme.lime

    private var installed: Bool { appState.permissions.locationOK }
    private var ready: Bool { installed && appState.permissions.requiredGranted }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.bottom, 20)

            if !installed {
                installPane
            } else if ready {
                readyPane
            } else {
                permissionsPane
            }
        }
        .padding(28)
        .frame(minWidth: 440, minHeight: installed ? 460 : 340, alignment: .topLeading)
        .onAppear {
            appState.permissions.refresh()
            if !installed {
                startInstall(auto: true)
            } else if !appState.permissions.micGranted {
                appState.permissions.requestMic()
            }
        }
        .onReceive(refresh) { _ in
            appState.permissions.refresh()
            if ready { finishIfReady() }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(installed ? (ready ? "You're ready" : "Two quick permissions") : "Install Dictaste")
                .font(.system(size: 26, weight: .bold, design: .rounded))
            Text(
                installed
                    ? (ready
                        ? "Hold fn or tap left Option to dictate."
                        : "Then you can dictate into any app.")
                    : "Needs to live in Applications so macOS keeps permissions."
            )
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Install (DMG / Downloads)

    private var installPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("The copy you opened is temporary. We’ll put Dictaste in Applications and reopen it.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if installing {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Installing…")
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)
            } else {
                Button {
                    startInstall(auto: false)
                } label: {
                    Text(installError ? "Try install again" : "Install to Applications")
                        .frame(maxWidth: .infinity)
                }
                .dictasteProminentButton()
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)

                if installError {
                    Text("Couldn’t copy automatically. Drag Dictaste into Applications, then open it from there.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Button("Show in Finder") {
                        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
                        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                    }
                }
            }
        }
    }

    // MARK: Permissions

    private var permissionsPane: some View {
        VStack(alignment: .leading, spacing: 12) {
            permCard(
                done: appState.permissions.micGranted,
                n: 1,
                title: "Microphone",
                detail: "So Dictaste can hear you.",
                actionTitle: "Allow Microphone"
            ) {
                appState.permissions.requestMic()
            }

            permCard(
                done: appState.permissions.axGranted,
                n: 2,
                title: "Accessibility",
                detail: "So it can type into whatever app you’re in.",
                actionTitle: "Open Accessibility Settings"
            ) {
                appState.permissions.requestAccessibility()
            }

            if !showKeyboard {
                Button("Keyboard shortcut (optional)") {
                    showKeyboard = true
                }
                .font(.caption)
                .padding(.top, 4)
            } else {
                keyboardCard
            }
        }
    }

    private var keyboardCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Hold-fn dictation")
                .font(.subheadline.weight(.semibold))
            Text("Set “Press 🌐 key to” → Do Nothing, or skip and use left Option.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Button("Open Keyboard Settings") {
                    appState.permissions.openKeyboardSettings()
                }
                Button("Skip") {
                    appState.optionTapEnabled = true
                    showKeyboard = false
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .dictasteGlass(cornerRadius: 16, tint: Color.white, glow: Color.white.opacity(0.12), interactive: false)
    }

    private var readyPane: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Microphone and Accessibility are on.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(DictasteTheme.lime)
                .font(.subheadline.weight(.semibold))

            Button {
                finishIfReady(force: true)
            } label: {
                Text("Start dictating")
                    .frame(maxWidth: .infinity)
            }
            .dictasteProminentButton()
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
    }

    private func permCard(
        done: Bool,
        n: Int,
        title: String,
        detail: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(done ? DictasteTheme.lime.opacity(0.18) : Color.primary.opacity(0.06))
                    .frame(width: 28, height: 28)
                if done {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DictasteTheme.lime)
                } else {
                    Text("\(n)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !done {
                    Button(actionTitle) {
                        FeedbackEngine.shared.tap()
                        action()
                    }
                    .dictasteGlassButton()
                    .padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .dictasteGlass(cornerRadius: 16, tint: Color.white, glow: Color.white.opacity(0.12), interactive: false)
    }

    // MARK: Actions

    private func startInstall(auto: Bool) {
        if auto {
            guard !didAutoInstall else { return }
            didAutoInstall = true
        }
        installError = false
        installing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + (auto ? 0.35 : 0.05)) {
            let ok = appState.permissions.installToApplicationsAndRelaunch()
            if !ok {
                FeedbackEngine.shared.error()
                installing = false
                installError = true
            }
        }
    }

    private func finishIfReady(force: Bool = false) {
        guard ready, !closing else { return }
        closing = true
        FeedbackEngine.shared.confirm()
        appState.hotkey.startIfPossible()
        let delay: TimeInterval = force ? 0 : 0.5
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            NSApp.keyWindow?.close()
        }
    }
}
