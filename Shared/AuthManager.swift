import Foundation
import Combine

struct VIPStatus: Codable, Equatable {
    let isActive: Bool
    let unlimited: Bool?
    let expiresAt: String?
    let expiresFormatted: String?
    let daysLeft: Int?
    let expired: Bool?

    enum CodingKeys: String, CodingKey {
        case isActive = "is_active"
        case unlimited
        case expiresAt = "expires_at"
        case expiresFormatted = "expires_formatted"
        case daysLeft = "days_left"
        case expired
    }
}

struct TVPairCodeResponse: Codable {
    let shortCode: String
    let expiresIn: Int
    let pairUrl: String
    let qrUrl: String

    enum CodingKeys: String, CodingKey {
        case shortCode = "short_code"
        case expiresIn = "expires_in"
        case pairUrl = "pair_url"
        case qrUrl = "qr_url"
    }
}

struct TVPairPollResponse: Codable {
    let status: String
    let token: String?
}

@MainActor
final class AuthManager: ObservableObject {
    static let shared = AuthManager()

    private let tokenKey = "kinoteko_vip_token"

    @Published var token: String {
        didSet {
            UserDefaults.standard.set(token, forKey: tokenKey)
        }
    }
    @Published var vipStatus: VIPStatus?
    @Published var isAuthenticated: Bool = false
    @Published var isChecking: Bool = false
    @Published var errorMessage: String?

    let session: URLSession

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.httpCookieStorage = HTTPCookieStorage.shared
        cfg.httpCookieAcceptPolicy = .always
        cfg.httpShouldSetCookies = true
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: cfg)
        self.token = UserDefaults.standard.string(forKey: tokenKey) ?? ""
    }

    func verifyStoredToken() async {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            isAuthenticated = false
            vipStatus = nil
            return
        }
        await verify(token: trimmed)
    }

    @discardableResult
    func verify(token candidate: String) async -> Bool {
        let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Введите токен доступа"
            return false
        }

        isChecking = true
        errorMessage = nil
        defer { isChecking = false }

        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(KinotekoConfig.authBaseURL)/verify?token=\(encoded)") else {
            errorMessage = "Некорректный токен"
            return false
        }

        do {
            let (data, _) = try await session.data(from: url)
            let decoded = try JSONDecoder().decode(VIPStatus.self, from: data)
            self.vipStatus = decoded
            if decoded.isActive {
                self.token = trimmed
                self.isAuthenticated = true
                return true
            } else {
                self.isAuthenticated = false
                self.errorMessage = (decoded.expired == true) ? "Срок действия подписки истёк" : "Токен недействителен"
                return false
            }
        } catch {
            self.errorMessage = "Ошибка сети: \(error.localizedDescription)"
            return false
        }
    }

    func requestTVPairCode() async throws -> TVPairCodeResponse {
        guard let url = URL(string: "\(KinotekoConfig.authBaseURL)/tv-code") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        let (data, _) = try await session.data(for: req)
        return try JSONDecoder().decode(TVPairCodeResponse.self, from: data)
    }

    func pollTVPairCode(_ code: String) async throws -> TVPairPollResponse {
        guard let url = URL(string: "\(KinotekoConfig.authBaseURL)/tv-code/\(code)") else {
            throw URLError(.badURL)
        }
        let (data, _) = try await session.data(from: url)
        let res = try JSONDecoder().decode(TVPairPollResponse.self, from: data)
        if res.status == "paired", let newToken = res.token, !newToken.isEmpty {
            _ = await verify(token: newToken)
        }
        return res
    }

    func logout() {
        token = ""
        vipStatus = nil
        isAuthenticated = false
        if let cookies = HTTPCookieStorage.shared.cookies(for: KinotekoConfig.baseURL) {
            for c in cookies { HTTPCookieStorage.shared.deleteCookie(c) }
        }
    }
}
