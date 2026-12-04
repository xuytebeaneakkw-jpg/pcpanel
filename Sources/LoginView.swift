import SwiftUI

struct LoginView: View {
    @EnvironmentObject var s: Session
    @State private var password = ""
    @State private var reveal = false
    @State private var busy = false
    @State private var error = ""
    @State private var appeared = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .glass(Circle())
                    .padding(.top, 70)

                Text("Подключение к ПК")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(.white)

                Text("Запусти программу на компьютере, нажми в ней «Телефон» и введи показанный адрес и свой пароль.")
                    .font(.system(size: 15.5))
                    .foregroundStyle(.white.opacity(0.65))

                field {
                    TextField("Адрес, например 192.168.1.50", text: $s.address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }

                field {
                    HStack {
                        Group {
                            if reveal {
                                TextField("Пароль", text: $password)
                            } else {
                                SecureField("Пароль", text: $password)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        Button(reveal ? "скрыть" : "показать") { reveal.toggle() }
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }

                Button {
                    Task { await connect() }
                } label: {
                    Group {
                        if busy { ProgressView().tint(.white) } else { Text("Подключиться") }
                    }
                    .font(.system(size: 16.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
                .glass(Capsule(), tint: Color.accentColor.opacity(0.7), interactive: true)
                .disabled(busy)

                if !error.isEmpty {
                    Text(error)
                        .font(.system(size: 14))
                        .foregroundStyle(Color(red: 1, green: 0.7, blue: 0.67))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                Button("Посмотреть демо без компьютера") { s.startDemo() }
                    .font(.system(size: 14.5))
                    .foregroundStyle(.white.opacity(0.75))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                HStack(spacing: 10) {
                    TelegramButton()
                    Spacer()
                    UpdatesButton()
                }
                .padding(.top, 6)

                SignatureMark()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 6)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 12)
            .animation(.easeOut(duration: 0.55), value: appeared)
        }
        .scrollDismissesKeyboard(.interactively)
        .animation(.easeInOut(duration: 0.3), value: error)
        .onAppear { appeared = true }
    }

    private func field<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .font(.system(size: 17))
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(height: 58)
            .glass(Capsule())
    }

    private func connect() async {
        error = ""
        busy = true
        defer { busy = false }
        do {
            try await s.login(password: password)
            password = ""
        } catch {
            self.error = error.localizedDescription
        }
    }
}
