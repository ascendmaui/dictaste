import AppKit
import SwiftUI

// MARK: - Brand (iOS 26 / Liquid Glass)

enum DictasteTheme {
    /// Brand lime from dictaste.com (#C8F542).
    static let lime = Color(red: 0.784, green: 0.961, blue: 0.259)
    static let limeDeep = Color(red: 0.42, green: 0.78, blue: 0.18)
    static let recRed = Color(red: 1.0, green: 0.35, blue: 0.37)
    static let recRedDeep = Color(red: 0.78, green: 0.12, blue: 0.24)
    static let readyGreen = Color(red: 0.24, green: 0.89, blue: 0.42)
    static let readyGreenDeep = Color(red: 0.06, green: 0.55, blue: 0.30)
    static let readBlue = Color(red: 0.45, green: 0.75, blue: 1.0)
    static let readBlueDeep = Color(red: 0.18, green: 0.42, blue: 0.95)
    static let glass = Color(red: 0.04, green: 0.07, blue: 0.06)
    static let ink = Color(red: 0.07, green: 0.08, blue: 0.10)

    static let snappy = Animation.spring(response: 0.32, dampingFraction: 0.78)
    static let island = Animation.spring(response: 0.42, dampingFraction: 0.82)
    static let press = Animation.spring(response: 0.22, dampingFraction: 0.70)

    static let limeGradient = LinearGradient(
        colors: [lime, limeDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let readyGradient = LinearGradient(
        colors: [readyGreen, readyGreenDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let recordGradient = LinearGradient(
        colors: [recRed, recRedDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let readGradient = LinearGradient(
        colors: [readBlue, readBlueDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - Native macOS 26 glass backdrop

final class ClearHostingView<Content: View>: NSHostingView<Content> {
    override var isOpaque: Bool { false }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        wantsLayer = true
        layer?.isOpaque = false
        layer?.backgroundColor = NSColor.clear.cgColor
    }
}

struct NativeGlass: NSViewRepresentable {
    var cornerRadius: CGFloat
    var tint: NSColor? = nil
    var clear: Bool = false

    func makeNSView(context: Context) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            glass.tintColor = tint
            glass.style = clear ? .clear : .regular
            glass.wantsLayer = true
            glass.layer?.isOpaque = false
            glass.layer?.backgroundColor = NSColor.clear.cgColor
            return glass
        }
        let fx = NSVisualEffectView()
        fx.material = .hudWindow
        fx.blendingMode = .behindWindow
        fx.state = .active
        fx.wantsLayer = true
        fx.layer?.cornerRadius = cornerRadius
        fx.layer?.cornerCurve = .continuous
        fx.layer?.masksToBounds = true
        return fx
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if #available(macOS 26.0, *), let glass = nsView as? NSGlassEffectView {
            glass.cornerRadius = cornerRadius
            glass.tintColor = tint
            glass.style = clear ? .clear : .regular
        } else {
            nsView.wantsLayer = true
            nsView.layer?.cornerRadius = cornerRadius
            nsView.layer?.cornerCurve = .continuous
            nsView.layer?.masksToBounds = true
        }
    }
}

// MARK: - Glass card

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat
    var tint: Color
    var glow: Color
    var capsule: Bool
    var interactive: Bool

    @ObservedObject private var ambient = AmbientLight.shared
    @State private var hovering = false
    @State private var hoverPoint: CGPoint = .zero

    func body(content: Content) -> some View {
        content
            .background { glassStack }
            .overlay { stroke }
            .overlay { specular }
            .clipShape(cardShape)
            .shadow(color: glow.opacity((hovering ? 0.42 : 0.28) * ambient.glowBoost), radius: hovering ? 16 : 12, y: 0)
            .shadow(color: .black.opacity(0.42 * ambient.surfaceOpacity), radius: 14, y: 8)
            .scaleEffect(hovering && interactive ? 1.015 : 1)
            .animation(DictasteTheme.press, value: hovering)
            .onHover { hovering = $0 }
            .onContinuousHover { phase in
                if case .active(let loc) = phase { hoverPoint = loc }
            }
    }

    private var cardShape: AnyShape {
        capsule
            ? AnyShape(Capsule(style: .continuous))
            : AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    @ViewBuilder
    private var glassStack: some View {
        ZStack {
            if ambient.reduceTransparency {
                cardShape.fill(DictasteTheme.ink.opacity(0.94))
            } else {
                NativeGlass(
                    cornerRadius: capsule ? 40 : cornerRadius,
                    tint: NSColor(tint).withAlphaComponent(0.22),
                    clear: false
                )
                // Keep the overlay thin so macOS 26 liquid glass can refract the desktop.
                cardShape.fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.06 * ambient.surfaceOpacity),
                            DictasteTheme.glass.opacity(0.22 * ambient.surfaceOpacity),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            cardShape.fill(tint.opacity(0.07 + (hovering ? 0.05 : 0)))
            cardShape.fill(
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.22 * ambient.glowBoost), location: 0),
                        .init(color: .white.opacity(0.05), location: 0.32),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
    }

    private var stroke: some View {
        cardShape.stroke(
            LinearGradient(
                colors: [
                    Color.white.opacity(0.55 * ambient.glowBoost),
                    glow.opacity(0.55),
                    glow.opacity(0.22),
                    Color.white.opacity(0.18),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            lineWidth: 1.15
        )
    }

    private var specular: some View {
        GeometryReader { geo in
            let x = hoverPoint.x / max(geo.size.width, 1)
            let y = hoverPoint.y / max(geo.size.height, 1)
            RadialGradient(
                colors: [
                    Color.white.opacity(hovering ? 0.28 * ambient.glowBoost : 0.08),
                    Color.white.opacity(0.04),
                    .clear,
                ],
                center: UnitPoint(x: hovering ? x : 0.22, y: hovering ? y : 0.12),
                startRadius: 2,
                endRadius: 92
            )
            .blendMode(.screen)
            .clipShape(cardShape)
        }
        .allowsHitTesting(false)
    }
}

private struct AnyShape: Shape {
    private let builder: (CGRect) -> Path
    init<S: Shape>(_ shape: S) {
        builder = { shape.path(in: $0) }
    }
    func path(in rect: CGRect) -> Path { builder(rect) }
}

extension View {
    func dictasteGlass(cornerRadius: CGFloat = 22, tint: Color = DictasteTheme.readyGreen, glow: Color = DictasteTheme.readyGreen, interactive: Bool = true) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, tint: tint, glow: glow, capsule: false, interactive: interactive))
    }

    func dictasteGlassCapsule(tint: Color = DictasteTheme.readyGreen, glow: Color = DictasteTheme.readyGreen, interactive: Bool = true) -> some View {
        modifier(GlassCardModifier(cornerRadius: 40, tint: tint, glow: glow, capsule: true, interactive: interactive))
    }

    @ViewBuilder
    func dictasteGlassButton() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(PressableGlassButtonStyle(prominent: false))
        }
    }

    @ViewBuilder
    func dictasteProminentButton() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(PressableGlassButtonStyle(prominent: true))
        }
    }
}

// MARK: - Buttons

struct PressableGlassButtonStyle: ButtonStyle {
    var prominent: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(prominent ? DictasteTheme.ink : Color.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background {
                Capsule(style: .continuous)
                    .fill(prominent ? DictasteTheme.lime : Color.white.opacity(configuration.isPressed ? 0.18 : 0.10))
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.38), lineWidth: 0.8)
                    }
                    .shadow(
                        color: (prominent ? DictasteTheme.lime : Color.black).opacity(configuration.isPressed ? 0.12 : 0.28),
                        radius: configuration.isPressed ? 2 : 8,
                        y: configuration.isPressed ? 0 : 3
                    )
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(DictasteTheme.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { pressed in
                if pressed { FeedbackEngine.shared.tap() }
            }
    }
}

/// Icon circle used in HUD / lists.
struct GlassIconButton: View {
    var systemName: String
    var tint: Color
    var size: CGFloat = 32
    var action: () -> Void
    @State private var pressed = false
    @State private var hovering = false

    var body: some View {
        Button {
            FeedbackEngine.shared.tap()
            action()
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [tint, tint.opacity(0.65)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: tint.opacity(hovering ? 0.65 : 0.4), radius: hovering ? 10 : 7)
                Image(systemName: systemName)
                    .font(.system(size: size * 0.38, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .scaleEffect(pressed ? 0.9 : hovering ? 1.06 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { _ in pressed = false }
        )
        .animation(DictasteTheme.press, value: pressed)
        .animation(DictasteTheme.press, value: hovering)
    }
}

// MARK: - Window scaffold

struct WindowScaffold<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    @ObservedObject private var ambient = AmbientLight.shared

    var body: some View {
        content
            .font(.system(.body, design: .rounded))
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                if ambient.reduceTransparency {
                    DictasteTheme.ink.opacity(0.96)
                } else {
                    NativeGlass(
                        cornerRadius: 0,
                        tint: NSColor(DictasteTheme.lime).withAlphaComponent(0.12)
                    )
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.06 * ambient.glowBoost),
                            DictasteTheme.ink.opacity(0.25),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
    }
}

enum GlassWindows {
    @MainActor
    static func present<V: View>(
        existing: inout NSWindow?,
        title: String,
        size: NSSize,
        minSize: NSSize? = nil,
        @ViewBuilder content: () -> V
    ) {
        if existing == nil {
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = title
            window.isReleasedWhenClosed = false
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .visible
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = true
            window.minSize = minSize ?? NSSize(width: 380, height: 280)
            window.collectionBehavior = [.fullScreenAuxiliary]
            window.contentView = ClearHostingView(
                rootView: WindowScaffold(title: title) { content() }
                    .frame(minWidth: (minSize ?? size).width, minHeight: (minSize ?? size).height)
            )
            window.center()
            existing = window
        }
        existing?.makeKeyAndOrderFront(nil)
        existing?.deminiaturize(nil)
        NSApp.activate(ignoringOtherApps: true)
        FeedbackEngine.shared.tap()
    }
}
