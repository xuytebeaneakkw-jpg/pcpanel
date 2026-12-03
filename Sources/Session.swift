import SwiftUI
import Security

// MARK: - Keychain (токен входа хранится безопасно)

enum Keychain {
    static func set(_ value: String, for key: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ key: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

// MARK: - Ответы сервера на ПК

struct LoginReply: Decodable { let ok: Bool; let token: String?; let error: String? }
struct StatusReply: Decodable { let ok: Bool?; let host: String? }
struct ActionReply: Decodable { let ok: Bool; let error: String? }

enum APIError: LocalizedError {
    case badAddress
    case unauthorized
    case offline
    case message(String)

    var errorDescription: String? {
        switch self {
        case .badAddress: return "Не получилось разобрать адрес. Введи его так: 192.168.1.50"
        case .unauthorized: return "Нужно войти заново."
        case .offline: return "ПК не отвечает. Проверь, что он включён, программа запущена и телефон в той же Wi-Fi сети."
        case .message(let m): return m
        }
    }
}

// MARK: - Сессия

@MainActor
final class Session: ObservableObject {
    @Published var address: String {
        didSet { UserDefaults.standard.set(address, forKey: "address") }
    }
    @Published var token: String {
        didSet { Keychain.set(token, for: "token") }
    }
    @Published var demo = false
    @Published var online = false
    @Published var latency = 0
    @Published var host = ""
    @Published var toast: String?

    private let http: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 5
        c.waitsForConnectivity = false
        return URLSession(configuration: c)
    }()

    init() {
        address = UserDefaults.standard.string(forKey: "address") ?? ""
        token = Keychain.get("token")
    }

    // MARK: адрес

    private func url(_ path: String) throws -> URL {
        var a = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !a.isEmpty else { throw APIError.badAddress }
        if !a.lowercased().hasPrefix("http") { a = "http://" + a }
        guard var c = URLComponents(string: a), c.host != nil else { throw APIError.badAddress }
        if c.port == nil { c.port = 8765 }
        c.path = path
        guard let u = c.url else { throw APIError.badAddress }
        return u
    }

    private func send<T: Decodable>(_ path: String,
                                    method: String = "GET",
                                    body: Data? = nil,
                                    auth: Bool = true) async throws -> T {
        var req = URLRequest(url: try url(path))
        req.httpMethod = method
        if auth { req.setValue(token, forHTTPHeaderField: "X-Auth") }
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        do {
            let (data, resp) = try await http.data(for: req)
            if let r = resp as? HTTPURLResponse, r.statusCode == 401 { throw APIError.unauthorized }
            return try JSONDecoder().decode(T.self, from: data)
        } catch let e as APIError {
            throw e
        } catch {
            throw APIError.offline
        }
    }

    // MARK: вход

    func login(password: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["password": password])
        let r: LoginReply = try await send("/login", method: "POST", body: body, auth: false)
        guard r.ok, let t = r.token else {
            throw APIError.message(r.error ?? "Неверный пароль")
        }
        token = t
        await refresh()
    }

    func startDemo() {
        demo = true
        online = true
        latency = 12
        host = "DEMO-PC"
    }

    func logout() {
        token = ""
        demo = false
        online = false
    }

    func signOut() async {
        if !demo && !token.isEmpty {
            let _: ActionReply? = try? await send("/logout", method: "POST")
        }
        logout()
    }

    // MARK: состояние и команды

    func refresh() async {
        if demo { online = true; return }
        guard !token.isEmpty else { return }
        let t0 = Date()
        do {
            let r: StatusReply = try await send("/data")
            latency = Int(Date().timeIntervalSince(t0) * 1000)
            if let h = r.host { host = h }
            online = true
        } catch APIError.unauthorized {
            logout()
        } catch {
            online = false
        }
    }

    func run(_ name: String, quiet: Bool = false) async {
        if demo {
            if !quiet { show("Демо-режим: команда не отправлена") }
            return
        }
        do {
            let r: ActionReply = try await send("/do/\(name)", method: "POST")
            if !quiet { show(r.ok ? "Готово" : (r.error ?? "Ошибка")) }
        } catch APIError.unauthorized {
            logout()
        } catch {
            if !quiet { show("ПК не отвечает") }
        }
    }

    func show(_ message: String) {
        toast = message
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            if toast == message { toast = nil }
        }
    }
}
