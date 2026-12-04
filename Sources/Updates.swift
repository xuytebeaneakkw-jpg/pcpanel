import SwiftUI

// MARK: - Описание новой версии (version.json в репозитории)

struct VersionInfo: Decodable {
    let version: String
    let notes: [String]?
    let date: String?
}

// MARK: - Проверка обновлений

@MainActor
final class UpdateChecker: ObservableObject {
    @Published private(set) var latest: VersionInfo?
    @Published private(set) var checking = false
    @Published private(set) var checkedOnce = false
    @Published var bannerHidden = false
    @Published var showSheet = false
    @Published var message: String?

    private let http: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 12
        c.waitsForConnectivity = false
        return URLSession(configuration: c)
    }()

    /// owner/repo, приходит из Info.plist (подставляется в GitHub Actions)
    var repo: String {
        let raw = Bundle.main.object(forInfoDictionaryKey: "GitHubRepo") as? String ?? ""
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var updateAvailable: Bool {
        guard let latest else { return false }
        return latest.version.compare(currentVersion, options: .numeric) == .orderedDescending
    }

    var releasesURL: URL? {
        repo.isEmpty ? nil : URL(string: "https://github.com/\(repo)/releases/latest")
    }

    private var feedURL: URL? {
        repo.isEmpty ? nil : URL(string: "https://raw.githubusercontent.com/\(repo)/main/version.json")
    }

    func check(manual: Bool = false) async {
        guard !checking else { return }
        guard let url = feedURL else {
            message = "Проверка обновлений не настроена."
            if manual { showSheet = true }
            return
        }

        checking = true
        message = nil
        defer {
            checking = false
            checkedOnce = true
        }

        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData

        do {
            let (data, resp) = try await http.data(for: req)
            guard let code = (resp as? HTTPURLResponse)?.statusCode, code == 200 else {
                throw URLError(.badServerResponse)
            }
            let info = try JSONDecoder().decode(VersionInfo.self, from: data)
            latest = info
            bannerHidden = UserDefaults.standard.string(forKey: "hiddenUpdate") == info.version
        } catch {
            message = "Не удалось проверить обновления. Проверьте интернет и попробуйте снова."
            if manual { showSheet = true }
        }
    }

    func hideBanner() {
        if let version = latest?.version {
            UserDefaults.standard.set(version, forKey: "hiddenUpdate")
        }
        withAnimation(.easeInOut(duration: 0.3)) {
            bannerHidden = true
        }
    }
}

// MARK: - Плашка «вышла новая версия»

struct UpdateBanner: View {
    @EnvironmentObject var u: UpdateChecker

    var body: some View {
        if let info = u.latest, u.updateAvailable, !u.bannerHidden {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.accentColor.opacity(0.55)))

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Версия \(info.version) уже доступна")
                            .font(.system(size: 15.5, weight: .semibold))
                        Text("у вас \(u.currentVersion)")
                            .font(.system(size: 12))
                            .opacity(0.6)
                    }
                    .foregroundStyle(.white)

                    Spacer(minLength: 0)
                }

                if let notes = info.notes, !notes.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(notes.prefix(4), id: \.self) { note in
                            HStack(alignment: .top, spacing: 8) {
                                Circle()
                                    .fill(.white.opacity(0.55))
                                    .frame(width: 4, height: 4)
                                    .padding(.top, 6)
                                Text(note)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.white.opacity(0.82))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    if let url = u.releasesURL {
                        Link(destination: url) {
                            Text("Скачать")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 22)
                                .frame(height: 38)
                                .background(Capsule().fill(Color.accentColor.opacity(0.75)))
                        }
                    }
                    Button {
                        u.hideBanner()
                    } label: {
                        Text("Позже")
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(.horizontal, 18)
                            .frame(height: 38)
                            .contentShape(Capsule())
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass(RoundedRectangle(cornerRadius: 26, style: .continuous),
                   tint: Color.accentColor.opacity(0.28))
            .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity),
                                    removal: .opacity))
        }
    }
}

// MARK: - Кнопка версии на экране

struct UpdatesButton: View {
    @EnvironmentObject var u: UpdateChecker

    var body: some View {
        Button {
            u.showSheet = true
            Task { await u.check(manual: true) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: u.updateAvailable ? "arrow.down.circle.fill" : "info.circle")
                Text(u.updateAvailable ? "Обновление \(u.latest?.version ?? "")" : "v\(u.currentVersion)")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white.opacity(0.85))
            .padding(.horizontal, 15)
            .frame(height: 40)
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
        .glass(Capsule(),
               tint: u.updateAvailable ? Color.accentColor.opacity(0.45) : nil,
               interactive: true)
        .animation(.easeInOut(duration: 0.3), value: u.updateAvailable)
    }
}

// MARK: - Лист «Обновления» со списком изменений

struct UpdatesSheet: View {
    @EnvironmentObject var u: UpdateChecker
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text("Установлено")
                            .foregroundStyle(.white.opacity(0.6))
                        Spacer()
                        Text(u.currentVersion)
                            .font(.system(size: 15, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                    .font(.system(size: 14))

                    if u.checking {
                        HStack(spacing: 10) {
                            ProgressView().tint(.white)
                            Text("Проверяем обновления…")
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    } else if let info = u.latest, u.updateAvailable {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Доступна версия \(info.version)")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(.white)

                            if let d = info.date, !d.isEmpty {
                                Text("вышла \(d)")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(.white.opacity(0.55))
                            }

                            if let notes = info.notes, !notes.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Что нового")
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.7))
                                    ForEach(notes, id: \.self) { note in
                                        HStack(alignment: .top, spacing: 8) {
                                            Circle()
                                                .fill(.white.opacity(0.5))
                                                .frame(width: 5, height: 5)
                                                .padding(.top, 7)
                                            Text(note)
                                                .font(.system(size: 14))
                                                .foregroundStyle(.white.opacity(0.85))
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                    }
                                }
                            }

                            if let url = u.releasesURL {
                                Link(destination: url) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.down.circle.fill")
                                        Text("Скачать \(info.version)")
                                    }
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                                    .background(Capsule().fill(Color.accentColor.opacity(0.75)))
                                }
                                .padding(.top, 4)
                            }
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glass(RoundedRectangle(cornerRadius: 28, style: .continuous),
                               tint: Color.accentColor.opacity(0.2))
                    } else if u.latest != nil {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(.green)
                            Text("У вас последняя версия")
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .font(.system(size: 15, weight: .medium))
                    }

                    if let m = u.message {
                        Text(m)
                            .font(.system(size: 13.5))
                            .foregroundStyle(Color(red: 1, green: 0.7, blue: 0.67))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button {
                        Task { await u.check(manual: true) }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                            Text("Проверить ещё раз")
                        }
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(PressStyle())
                    .glass(Capsule(), interactive: true)
                    .disabled(u.checking)

                    if let url = u.releasesURL {
                        Link("Все версии на GitHub", destination: url)
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.55))
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(20)
            }
            .background(Color(hex: 0x0C0C14).ignoresSafeArea())
            .navigationTitle("Обновления")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                        .foregroundStyle(.white)
                }
            }
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }
}
