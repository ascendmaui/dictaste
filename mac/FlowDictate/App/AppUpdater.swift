import AppKit
import Sparkle

/// Sparkle 2 auto-update. Feed + EdDSA public key live in Info.plist
/// (SUFeedURL / SUPublicEDKey). Daily background checks; the user confirms installs.
@MainActor
final class AppUpdater {
    static let shared = AppUpdater()

    private var controller: SPUStandardUpdaterController?

    private init() {}

    /// Called once from applicationDidFinishLaunching (not in --hud-preview / CLI modes).
    func start() {
        guard controller == nil else { return }
        controller = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
    }

    func checkForUpdates() {
        start()
        // Menu-bar (LSUIElement) app: bring Sparkle's window to the front.
        NSApp.activate(ignoringOtherApps: true)
        controller?.checkForUpdates(nil)
    }
}
