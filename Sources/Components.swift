import SwiftUI

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Плитка команды
struct TileButton: View {
    let icon: String
    let title: String
    let sub: String
    var danger = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(danger ? Color.red.opacity(0.65) : Color.accentColor.opacity(0.6)))
                Spacer(minLength: 8)
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                Text(sub)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(15)
            .frame(maxWidth: .infinity, minHeight: 122, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .glass(RoundedRectangle(cornerRadius: 30, style: .continuous),
               tint: danger ? Color.red.opacity(0.3) : nil,
               interactive: true)
    }
}

/// Круглая кнопка (назад, пауза, вперёд)
struct CircleButton: View {
    let icon: String
    let size: CGFloat
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .glass(Circle(), tint: prominent ? Color.accentColor.opacity(0.65) : nil, interactive: true)
    }
}

/// Кнопка с повтором: держишь палец, команда повторяется (громкость)
struct HoldButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder var label: () -> Label

    @State private var timer: Timer?
    @State private var pressed = false

    var body: some View {
        label()
            .opacity(pressed ? 0.55 : 1)
            .scaleEffect(pressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: pressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        Haptics.tap()
                        action()
                        timer = Timer.scheduledTimer(withTimeInterval: 0.24, repeats: true) { _ in
                            action()
                        }
                    }
                    .onEnded { _ in stop() }
            )
            .onDisappear { stop() }
    }

    private func stop() {
        pressed = false
        timer?.invalidate()
        timer = nil
    }
}

struct StatusPill: View {
    @EnvironmentObject var s: Session

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(s.online ? Color.green : Color.red)
                .frame(width: 8, height: 8)
                .shadow(color: s.online ? .green : .red, radius: 4)
                .animation(.easeInOut(duration: 0.35), value: s.online)
            Text(s.demo ? "демо" : (s.online ? "онлайн · \(s.latency) мс" : "нет связи"))
                .font(.system(size: 12.5))
                .foregroundStyle(.white.opacity(0.85))
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.3), value: s.latency)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .glass(Capsule())
    }
}

struct ToastView: View {
    @EnvironmentObject var s: Session

    var body: some View {
        Group {
            if let m = s.toast {
                Text(m)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .glass(Capsule())
                    .padding(.bottom, 30)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: s.toast)
    }
}

// MARK: - Telegram-группа

let telegramGroupURL = URL(string: "https://t.me/+ACR9Vll6IidhYWJi")!

struct TelegramButton: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            Haptics.tap()
            openURL(telegramGroupURL)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "paperplane.fill")
                Text("Telegram-группа")
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 16)
            .frame(height: 40)
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
        .glass(Capsule(), interactive: true)
    }
}

// MARK: - Подпись автора

struct SignatureMark: View {
    var body: some View {
        Text("by skr1mer")
            .font(.system(size: 11.5, weight: .medium, design: .rounded))
            .tracking(0.3)
            .foregroundStyle(.white.opacity(0.4))
    }
}
