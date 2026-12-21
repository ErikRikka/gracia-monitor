import Foundation

public enum APIError: LocalizedError, Sendable {
    case missingCookies
    case unauthorized
    case invalidURL
    case httpStatus(Int, String)
    case decodingFailed(String)
    case network(String)

    public var errorDescription: String? {
        switch self {
        case .missingCookies:
            return "Сессия не найдена. Выполните вход."
        case .unauthorized:
            return "Сессия истекла. Нажмите «Войти заново»."
        case .invalidURL:
            return "Некорректный адрес запроса."
        case .httpStatus(let code, let detail):
            return detail.isEmpty ? "Ошибка сервера HTTP \(code)" : "HTTP \(code): \(detail)"
        case .decodingFailed(let detail):
            return "Не удалось разобрать ответ API: \(detail)"
        case .network(let detail):
            return "Ошибка сети: \(detail)"
        }
    }
}

public actor GraciaAPIClient {
    public static let marketBaseURL = URL(string: "https://market.gracia.ai")!
    public static let webOrigin = "https://gracia.ai"

    private let cookieStore: CookieStoring
    private let session: URLSession
    private let decoder: JSONDecoder
    private var cachedCookies: [String: String]
    private var inFlightRefresh: Task<Bool, Never>?

    public init(cookieStore: CookieStoring = KeychainCookieStore(), session: URLSession? = nil) {
        self.cookieStore = cookieStore
        self.cachedCookies = cookieStore.loadCookies()
        self.decoder = JSONDecoder()

        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.httpShouldSetCookies = false
            config.httpCookieStorage = nil
            config.httpCookieAcceptPolicy = .never
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            config.timeoutIntervalForRequest = 25
            config.timeoutIntervalForResource = 45
            self.session = URLSession(configuration: config)
        }
    }

    public func hasSessionCookies() -> Bool {
        if cachedCookies.isEmpty {
            cachedCookies = cookieStore.loadCookies()
        }
        return cachedCookies["accessToken"] != nil || cachedCookies["refreshToken"] != nil
    }

    public func updateCookies(_ cookies: [String: String]) throws {
        var merged = cachedCookies
        for (key, value) in cookies where !value.isEmpty {
            merged[key] = value
        }
        cachedCookies = merged
        try cookieStore.saveCookies(merged)
    }

    public func clearSession() {
        cachedCookies = [:]
        cookieStore.clearCookies()
    }

    public func fetchUserInfo() async throws -> UserInfoDTO {
        let url = Self.marketBaseURL.appendingPathComponent("api/v1/settings/user/info")
        return try await getJSON(url: url, as: UserInfoDTO.self)
    }

    public func fetchTrainedSegments(
        recordsStart: Int = 0,
        pageSize: Int = 150,
        creator: String? = nil
    ) async throws -> TrainedSegmentsPageDTO {
        var components = URLComponents(
            url: Self.marketBaseURL.appendingPathComponent("orchestrator/api/v1/trained-segments"),
            resolvingAgainstBaseURL: false
        )
        var queryItems = [
            URLQueryItem(name: "recordsStart", value: String(recordsStart)),
            URLQueryItem(name: "pageSize", value: String(pageSize)),
            URLQueryItem(name: "sortField", value: "updatedAt"),
            URLQueryItem(name: "sortDirection", value: "DESC")
        ]
        if let creator, !creator.isEmpty {
            queryItems.append(URLQueryItem(name: "creator", value: creator))
        }
        components?.queryItems = queryItems
        guard let url = components?.url else { throw APIError.invalidURL }
        return try await getJSON(url: url, as: TrainedSegmentsPageDTO.self)
    }

    public func fetchDatasetGroupFilterOptions() async throws -> [DatasetGroupFilterOptionDTO] {
        let url = Self.marketBaseURL.appendingPathComponent("orchestrator/api/dataset-groups/filter-options")
        return try await getJSON(url: url, as: [DatasetGroupFilterOptionDTO].self)
    }

    public func fetchOrganizationCredits() async throws -> OrganizationCreditsDTO {
        let url = Self.marketBaseURL.appendingPathComponent("orchestrator/api/v1/organization-credits")
        return try await getJSON(url: url, as: OrganizationCreditsDTO.self)
    }

    public func fetchDatasetGroupDetail(groupId: String) async throws -> DatasetGroupDetailDTO {
        let encoded = groupId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? groupId
        let url = Self.marketBaseURL.appendingPathComponent("orchestrator/api/dataset-groups/\(encoded)")
        return try await getJSON(url: url, as: DatasetGroupDetailDTO.self)
    }

    public func fetchAlignments(datasetId: String) async throws -> [AlignmentDetailDTO] {
        var components = URLComponents(
            url: Self.marketBaseURL.appendingPathComponent("orchestrator/api/alignments/list"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [URLQueryItem(name: "datasetId", value: datasetId)]
        guard let url = components?.url else { throw APIError.invalidURL }
        return try await getJSON(url: url, as: [AlignmentDetailDTO].self)
    }

    private func getJSON<T: Decodable>(url: URL, as type: T.Type) async throws -> T {
        let data = try await sendWithRefresh(url: url, method: "GET")
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decodingFailed(error.localizedDescription)
        }
    }

    private func sendWithRefresh(url: URL, method: String, didRetry: Bool = false) async throws -> Data {
        if cachedCookies.isEmpty {
            cachedCookies = cookieStore.loadCookies()
        }
        guard !cachedCookies.isEmpty else {
            throw APIError.missingCookies
        }

        let (data, response) = try await performRequest(url: url, method: method)

        guard let http = response as? HTTPURLResponse else {
            throw APIError.network("Некорректный HTTP-ответ")
        }

        mergeSetCookies(from: http, url: url)

        if http.statusCode == 401 || http.statusCode == 403 {
            if didRetry {
                throw APIError.unauthorized
            }
            let refreshed = await refreshSessionSingleFlight()
            guard refreshed else {
                throw APIError.unauthorized
            }
            return try await sendWithRefresh(url: url, method: method, didRetry: true)
        }

        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8)?.prefix(180) ?? ""
            throw APIError.httpStatus(http.statusCode, String(body))
        }

        return data
    }

    private func performRequest(url: URL, method: String) async throws -> (Data, URLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(Self.webOrigin, forHTTPHeaderField: "Origin")
        request.setValue("\(Self.webOrigin)/", forHTTPHeaderField: "Referer")
        request.setValue(serializedCookieHeader(), forHTTPHeaderField: "Cookie")

        do {
            return try await session.data(for: request)
        } catch {
            throw APIError.network(error.localizedDescription)
        }
    }

    private func refreshSessionSingleFlight() async -> Bool {
        if let existing = inFlightRefresh {
            return await existing.value
        }

        let task = Task<Bool, Never> { [weak self] in
            guard let self else { return false }
            return await self.performRefresh()
        }
        inFlightRefresh = task
        let result = await task.value
        inFlightRefresh = nil
        return result
    }

    private func performRefresh() async -> Bool {
        let url = Self.marketBaseURL.appendingPathComponent("api/v1/auth/refresh")
        do {
            let (_, response) = try await performRequest(url: url, method: "POST")
            guard let http = response as? HTTPURLResponse else { return false }
            mergeSetCookies(from: http, url: url)
            return (200...299).contains(http.statusCode)
        } catch {
            return false
        }
    }

    private func serializedCookieHeader() -> String {
        cachedCookies
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: "; ")
    }

    private func mergeSetCookies(from response: HTTPURLResponse, url: URL) {
        var stringHeaders: [String: String] = [:]
        for (key, value) in response.allHeaderFields {
            if let k = key as? String, let v = value as? String {
                stringHeaders[k] = v
            }
        }
        let parsed = HTTPCookie.cookies(withResponseHeaderFields: stringHeaders, for: url)
        guard !parsed.isEmpty else { return }

        var updated = cachedCookies
        for cookie in parsed where !cookie.value.isEmpty {
            updated[cookie.name] = cookie.value
        }
        cachedCookies = updated
        try? cookieStore.saveCookies(updated)
    }
}
