import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

struct Theme {
    let base: Color
    let blobs: [Color]
    let accent: Color
}

let themes: [Theme] = [
    // Закат
    Theme(base: Color(hex: 0x16081F),
          blobs: [Color(hex: 0xFF6A3D), Color(hex: 0xFF3A78), Color(hex: 0x7C48FF), Color(hex: 0xFFBE50)],
          accent: Color(hex: 0xFF8A4C)),
    // Океан
    Theme(base: Color(hex: 0x061226),
          blobs: [Color(hex: 0x1E7BFF), Color(hex: 0x00D4C8), Color(hex: 0x6A5CFF), Color(hex: 0x26C6FF)],
          accent: Color(hex: 0x4CB8FF)),
    // Мята
    Theme(base: Color(hex: 0x07150F),
          blobs: [Color(hex: 0x34D399), Color(hex: 0x14B8A6), Color(hex: 0x84CC16), Color(hex: 0xFACC15)],
          accent: Color(hex: 0x4CD9A0)),
    // Сакура
    Theme(base: Color(hex: 0x1A0A14),
          blobs: [Color(hex: 0xFF69A0), Color(hex: 0xBE5AFF), Color(hex: 0xFFA08C), Color(hex: 0x7864FF)],
          accent: Color(hex: 0xFF7EB3)),
    // Ночь
    Theme(base: Color(hex: 0x080811),
          blobs: [Color(hex: 0x4F46E5), Color(hex: 0x3B82F6), Color(hex: 0x9333EA), Color(hex: 0x0EA5E9)],
          accent: Color(hex: 0x8B9BFF))
]

// MARK: - Цветной фон, под которым «живёт» стекло

struct GlassBackground: View {
    let theme: Theme
    @State private var moved = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                theme.base
                blob(theme.blobs[0], w, w * (moved ? 0.10 : 0.30), h * (moved ? 0.15 : 0.25), scale: moved ? 1.10 : 0.94)
                blob(theme.blobs[1], w, w * (moved ? 0.90 : 0.75), h * (moved ? 0.30 : 0.20), scale: moved ? 0.95 : 1.08)
                blob(theme.blobs[2], w, w * (moved ? 0.60 : 0.80), h * (moved ? 0.90 : 0.75), scale: moved ? 1.06 : 0.92)
                blob(theme.blobs[3], w, w * (moved ? 0.20 : 0.10), h * (moved ? 0.70 : 0.85), scale: moved ? 0.92 : 1.05)
            }
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 1.1), value: theme.accent)
        .onAppear {
            withAnimation(.easeInOut(duration: 18).repeatForever(autoreverses: true)) {
                moved = true
            }
        }
    }

    private func blob(_ color: Color, _ w: CGFloat, _ x: CGFloat, _ y: CGFloat, scale: CGFloat) -> some View {
        Circle()
            .fill(color.opacity(0.75))
            .frame(width: w * 0.9, height: w * 0.9)
            .scaleEffect(scale)
            .blur(radius: 70)
            .position(x: x, y: y)
    }
}

// MARK: - Стекло

extension View {
    /// На iOS 26 и новее: настоящий Liquid Glass. На старых версиях: матовое стекло с подсветкой кромки.
    @ViewBuilder
    func glass<S: InsettableShape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(Glass.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            legacyGlass(shape, tint: tint)
        }
        #else
        legacyGlass(shape, tint: tint)
        #endif
    }

    func legacyGlass<S: InsettableShape>(_ shape: S, tint: Color?) -> some View {
        self
            .background(shape.fill(tint ?? Color.clear))
            .background(.ultraThinMaterial, in: shape)
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.55), .white.opacity(0.05), .white.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: .black.opacity(0.25), radius: 14, y: 8)
    }
}
