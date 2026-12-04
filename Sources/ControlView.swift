import SwiftUI

struct ControlView: View {
    @EnvironmentObject var s: Session
    @EnvironmentObject var u: UpdateChecker
    @Binding var themeIndex: Int

    @State private var pending: Confirm?
    @State private var showConfirm = false

    struct Confirm {
        let action: String
        let title: String
        let text: String
        let yes: String
    }

    struct TileData: Identifiable {
        let id: String
        let icon: String
        let title: String
        let sub: String
        var danger = false
    }

    static let confirms: [String: Confirm] = [
        "shutdown": Confirm(action: "shutdown",
                            title: "Точно выключить ПК?",
                            text: "Компьютер выключится через 30 секунд. Передумаешь: нажми «Отменить выключение».",
                            yes: "Да, выключить"),
        "restart": Confirm(action: "restart",
                           title: "Точно перезагрузить?",
                           text: "Перезагрузка начнётся через 30 секунд. Несохранённая работа может потеряться.",
                           yes: "Да, перезагрузить"),
        "sleep": Confirm(action: "sleep",
                         title: "Точно отправить в сон?",
                         text: "Разбудить ПК с телефона не получится, только на самом компьютере.",
                         yes: "Да, в сон")
    ]

    static let tiles: [TileData] = [
        TileData(id: "lock", icon: "lock.fill", title: "Заблокировать", sub: "Экран входа"),
        TileData(id: "sleep", icon: "moon.fill", title: "Сон", sub: "Режим сна"),
        TileData(id: "screenon", icon: "sun.max.fill", title: "Включить экран", sub: "Разбудить монитор"),
        TileData(id: "screenoff", icon: "tv.slash", title: "Выключить экран", sub: "Погасить монитор"),
        TileData(id: "restart", icon: "arrow.clockwise", title: "Перезагрузка", sub: "Через 30 секунд", danger: true),
        TileData(id: "shutdown", icon: "power", title: "Выключить ПК", sub: "Через 30 секунд", danger: true)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header

                UpdateBanner()
                    .padding(.top, 14)
                    .animation(.spring(response: 0.45, dampingFraction: 0.85), value: u.updateAvailable)
                    .animation(.spring(response: 0.45, dampingFraction: 0.85), value: u.bannerHidden)

                Text("Пульт")
                    .font(.system(size: 46, weight: .bold))
                    .tracking(-1.2)
                    .foregroundStyle(.white)
                    .padding(.top, 20)
                    .padding(.horizontal, 6)
                Text("Управление компьютером по Wi-Fi")
                    .font(.system(size: 15.5))
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.horizontal, 6)

                sectionTitle("Питание")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                    ForEach(Self.tiles) { t in
                        TileButton(icon: t.icon, title: t.title, sub: t.sub, danger: t.danger) {
                            ask(t.id)
                        }
                        .scrollTransition(.interactive, axis: .vertical) { content, phase in
                            content
                                .opacity(phase.isIdentity ? 1 : 0.55)
                                .scaleEffect(phase.isIdentity ? 1 : 0.96)
                        }
                    }
                }

                Button {
                    fire("cancel")
                } label: {
                    Text("Отменить выключение или перезагрузку")
                        .font(.system(size: 14.5))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .glass(Capsule(), interactive: true)
                .padding(.top, 12)

                sectionTitle("Звук и медиа")
                deck

                footer
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .confirmationDialog(pending?.title ?? "",
                            isPresented: $showConfirm,
                            titleVisibility: .visible,
                            presenting: pending) { c in
            Button(c.yes, role: .destructive) { fire(c.action) }
            Button("Отмена", role: .cancel) {}
        } message: { c in
            Text(c.text)
        }
        .task {
            while !Task.isCancelled {
                await s.refresh()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    // MARK: части экрана

    private var header: some View {
        HStack {
            Text(s.host.isEmpty ? "Компьютер" : s.host)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.65))
                .lineLimit(1)
                .padding(.leading, 6)
                .contentTransition(.opacity)
            Spacer()
            StatusPill()
        }
        .padding(.top, 8)
    }

    private func sectionTitle(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white.opacity(0.65))
            .padding(.horizontal, 8)
            .padding(.top, 28)
            .padding(.bottom, 10)
    }

    private var deck: some View {
        VStack(spacing: 24) {
            HStack(spacing: 24) {
                CircleButton(icon: "backward.fill", size: 60) { fire("prev") }
                CircleButton(icon: "playpause.fill", size: 88, prominent: true) { fire("play") }
                CircleButton(icon: "forward.fill", size: 60) { fire("next") }
            }

            HStack(spacing: 0) {
                HoldButton(action: { Task { await s.run("vol_down", quiet: true) } }) {
                    volLabel("speaker.wave.1.fill", "Тише")
                }
                Button { fire("mute") } label: {
                    volLabel("speaker.slash.fill", "Без звука")
                }
                .buttonStyle(.plain)
                HoldButton(action: { Task { await s.run("vol_up", quiet: true) } }) {
                    volLabel("speaker.wave.3.fill", "Громче")
                }
            }
            .glass(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .glass(RoundedRectangle(cornerRadius: 36, style: .continuous))
    }

    private func volLabel(_ icon: String, _ text: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold))
            Text(text).font(.system(size: 11.5))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: 70)
        .contentShape(Rectangle())
    }

    private var footer: some View {
        VStack(spacing: 12) {
            HStack {
                HStack(spacing: 12) {
                    ForEach(themes.indices, id: \.self) { i in
                        Circle()
                            .fill(LinearGradient(colors: [themes[i].blobs[0], themes[i].blobs[2]],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 22, height: 22)
                            .overlay(
                                Circle()
                                    .stroke(Color.white, lineWidth: i == themeIndex ? 2 : 0)
                                    .padding(-3)
                            )
                            .scaleEffect(i == themeIndex ? 1.12 : 1)
                            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: themeIndex)
                            .onTapGesture {
                                Haptics.tap()
                                withAnimation(.easeInOut(duration: 0.4)) { themeIndex = i }
                            }
                    }
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .glass(Capsule())

                Spacer()

                Button {
                    Task { await s.signOut() }
                } label: {
                    Text(s.demo ? "Выйти из демо" : "Выйти")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .glass(Capsule(), interactive: true)
            }

            HStack(spacing: 10) {
                TelegramButton()
                Spacer()
                UpdatesButton()
            }

            SignatureMark()
                .padding(.top, 2)
        }
        .padding(.top, 34)
    }

    // MARK: действия

    private func fire(_ action: String) {
        Haptics.tap()
        Task { await s.run(action) }
    }

    private func ask(_ action: String) {
        if let c = Self.confirms[action] {
            pending = c
            showConfirm = true
        } else {
            fire(action)
        }
    }
}
