import AppKit
import Combine
import Darwin
import IOKit
import IOKit.graphics
import SwiftUI

/// Trackpad haptics, quiet UI clicks, and ambient-light adaptation.
@MainActor
final class FeedbackEngine {
    static let shared = FeedbackEngine()

    var soundsEnabled: Bool {
        get { (UserDefaults.standard.object(forKey: "uiSoundsEnabled") as? Bool) ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "uiSoundsEnabled") }
    }

    var hapticsEnabled: Bool {
        get { (UserDefaults.standard.object(forKey: "uiHapticsEnabled") as? Bool) ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "uiHapticsEnabled") }
    }

    private var lastTap = Date.distantPast

    func tap() {
        haptic(.generic)
        sound("Tink", volume: 0.11)
    }

    func confirm() {
        haptic(.levelChange)
        sound("Glass", volume: 0.13)
    }

    func startRecord() {
        haptic(.generic)
        sound("Pop", volume: 0.20)
    }

    func stopRecord() {
        haptic(.alignment)
        sound("Tink", volume: 0.14)
    }

    func error() {
        haptic(.generic)
        sound("Basso", volume: 0.16)
    }

    func toggle() {
        haptic(.levelChange)
        sound("Tink", volume: 0.10)
    }

    func hoverTick() {
        // Intentionally silent — hover haptics are too noisy on a trackpad.
    }

    private func haptic(_ pattern: NSHapticFeedbackManager.FeedbackPattern) {
        guard hapticsEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }

    private func sound(_ name: String, volume: Float) {
        guard soundsEnabled else { return }
        let now = Date()
        // Debounce so rapid button mashes don't stack system sounds.
        guard now.timeIntervalSince(lastTap) > 0.045 else { return }
        lastTap = now
        guard let template = NSSound(named: NSSound.Name(name)) else { return }
        let copy = template.copy() as? NSSound ?? template
        copy.volume = volume
        copy.play()
    }
}

/// Screen brightness + accessibility + appearance → HUD glow / opacity.
@MainActor
final class AmbientLight: ObservableObject {
    static let shared = AmbientLight()

    @Published var brightness: Double = 0.65
    @Published var glowBoost: Double = 1.0
    @Published var surfaceOpacity: Double = 0.9
    @Published var reduceTransparency = false
    @Published var increaseContrast = false
    @Published var isDark = true

    var lightAdaptive: Bool {
        get { (UserDefaults.standard.object(forKey: "uiLightAdaptive") as? Bool) ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: "uiLightAdaptive")
            refresh()
        }
    }

    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []

    func start() {
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        let nc = NSWorkspace.shared.notificationCenter
        observers.append(nc.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        })
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        })
    }

    func refresh() {
        reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        increaseContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

        let raw = DisplayBrightness.current() ?? (isDark ? 0.38 : 0.78)
        brightness = min(1, max(0, raw))

        guard lightAdaptive, !reduceTransparency else {
            glowBoost = reduceTransparency ? 0.35 : 1.0
            surfaceOpacity = 1.0
            return
        }

        // Bright room / max backlight → quieter glow so the HUD isn't a flashlight.
        // Dark room → richer glow, slightly more transparent glass.
        glowBoost = 0.55 + (1.0 - brightness) * 0.75
        surfaceOpacity = 0.70 + brightness * 0.28
        if increaseContrast {
            surfaceOpacity = min(1, surfaceOpacity + 0.12)
            glowBoost *= 0.85
        }
    }
}

enum DisplayBrightness {
    /// Best-effort readout of the main display backlight. Nil on failure.
    static func current() -> Double? {
        var service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var value: Float = 0
        let status = IODisplayGetFloatParameter(service, 0, "brightness" as CFString, &value)
        guard status == KERN_SUCCESS, value >= 0, value <= 1.5 else { return nil }
        return Double(min(1, value))
    }
}
