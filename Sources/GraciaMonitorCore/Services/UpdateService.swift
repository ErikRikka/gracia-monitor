import Foundation

public struct AppVersion: Comparable, Sendable, Equatable, CustomStringConvertible {
    public let raw: String
    public let major: Int
    public let minorHundredths: Int
    public let extra: [Int]

    public var description: String { raw }

    public init(_ raw: String) {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^[vV]", with: "", options: .regularExpression)
        self.raw = cleaned.isEmpty ? "0" : cleaned

        let numericParts = cleaned
            .split(whereSeparator: { !$0.isNumber })
            .map(String.init)

        guard !numericParts.isEmpty else {
            self.major = 0
            self.minorHundredths = 0
            self.extra = []
            return
        }

        self.major = Int(numericParts[0]) ?? 0

        if numericParts.count >= 2 {
            let second = numericParts[1]
            let padded = second.count < 2
                ? second.padding(toLength: 2, withPad: "0", startingAt: 0)
                : second
            self.minorHundredths = Int(padded) ?? 0
        } else {
            self.minorHundredths = 0
        }

        if numericParts.count >= 3 {
            var tail = numericParts[2...].compactMap(Int.init)
            while let last = tail.last, last == 0 {
                tail.removeLast()
            }
            self.extra = tail
        } else {
            self.extra = []
        }
    }

    public static func == (lhs: AppVersion, rhs: AppVersion) -> Bool {
        lhs.major == rhs.major &&
        lhs.minorHundredths == rhs.minorHundredths &&
        lhs.extra == rhs.extra
    }

    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minorHundredths != rhs.minorHundredths { return lhs.minorHundredths < rhs.minorHundredths }
        let maxCount = max(lhs.extra.count, rhs.extra.count)
        for index in 0..<maxCount {
            let lVal = index < lhs.extra.count ? lhs.extra[index] : 0
            let rVal = index < rhs.extra.count ? rhs.extra[index] : 0
            if lVal != rVal { return lVal < rVal }
        }
        return false
    }
}

public struct GitHubReleaseDTO: Codable, Sendable, Equatable {
    public let tagName: String
    public let name: String?
    public let body: String?
    public let htmlUrl: String
    public let publishedAt: String?
    public let draft: Bool?
    public let prerelease: Bool?
    public let assets: [GitHubAssetDTO]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlUrl = "html_url"
        case publishedAt = "published_at"
        case draft
        case prerelease
        case assets
    }

    public init(
        tagName: String,
        name: String? = nil,
        body: String? = nil,
        htmlUrl: String,
        publishedAt: String? = nil,
        draft: Bool? = false,
        prerelease: Bool? = false,
        assets: [GitHubAssetDTO]
    ) {
        self.tagName = tagName
        self.name = name
        self.body = body
        self.htmlUrl = htmlUrl
        self.publishedAt = publishedAt
        self.draft = draft
        self.prerelease = prerelease
        self.assets = assets
    }
}

public struct GitHubAssetDTO: Codable, Sendable, Equatable {
    public let name: String
    public let browserDownloadUrl: String
    public let size: Int?

    enum CodingKeys: String, CodingKey {
        case name
        case browserDownloadUrl = "browser_download_url"
        case size
    }

    public init(name: String, browserDownloadUrl: String, size: Int? = nil) {
        self.name = name
        self.browserDownloadUrl = browserDownloadUrl
        self.size = size
    }
}

public struct UpdateReleaseInfo: Sendable, Equatable {
    public let version: String
    public let tagName: String
    public let notes: String
    public let htmlURL: URL
    public let zipURL: URL
    public let zipFileName: String
    public let checksumsURL: URL?
    public let publishedAt: Date?

    public init(
        version: String,
        tagName: String,
        notes: String,
        htmlURL: URL,
        zipURL: URL,
        zipFileName: String,
        checksumsURL: URL?,
        publishedAt: Date?
    ) {
        self.version = version
        self.tagName = tagName
        self.notes = notes
        self.htmlURL = htmlURL
        self.zipURL = zipURL
        self.zipFileName = zipFileName
        self.checksumsURL = checksumsURL
        self.publishedAt = publishedAt
    }
}

public enum UpdateCheckResult: Sendable, Equatable {
    case upToDate(current: String)
    case available(UpdateReleaseInfo)
}

public enum UpdateServiceError: LocalizedError, Sendable {
    case invalidResponse
    case httpStatus(Int)
    case missingZipAsset
    case invalidURL
    case network(String)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid update server response."
        case .httpStatus(let code):
            return "GitHub returned HTTP \(code)."
        case .missingZipAsset:
            return "Release archive not found."
        case .invalidURL:
            return "Invalid update URL."
        case .network(let detail):
            return detail
        }
    }
}

public enum ChecksumParser {
    public static func parse(_ text: String) -> [String: String] {
        var result: [String: String] = [:]
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parts = line.split(maxSplits: 1, whereSeparator: { $0 == " " || $0 == "\t" })
            guard parts.count == 2 else { continue }
            let hash = String(parts[0]).lowercased()
            guard hash.count == 64, hash.allSatisfy({ $0.isHexDigit }) else { continue }
            var fileName = String(parts[1]).trimmingCharacters(in: .whitespaces)
            if fileName.hasPrefix("*") {
                fileName.removeFirst()
            }
            let baseName = (fileName as NSString).lastPathComponent
            if !baseName.isEmpty {
                result[baseName] = hash
            }
        }
        return result
    }
}

public actor UpdateService {
    public static let repoOwner = "ErikRikka"
    public static let repoName = "gracia-monitor"
    public static let preferredZipName = "Gracia-Monitor-macos-universal.zip"
    public static let checksumsFileName = "checksums.txt"

    public static var releasesLatestAPIURL: URL {
        URL(string: "https://api.github.com/repos/\(repoOwner)/\(repoName)/releases/latest")!
    }

    public static var releasesPageURL: URL {
        URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/latest")!
    }

    private let session: URLSession

    public init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            config.timeoutIntervalForRequest = 15
            config.timeoutIntervalForResource = 30
            self.session = URLSession(configuration: config)
        }
    }

    public func checkForUpdates(currentVersion: String) async throws -> UpdateCheckResult {
        var request = URLRequest(url: Self.releasesLatestAPIURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("GraciaMonitor/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw UpdateServiceError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw UpdateServiceError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw UpdateServiceError.httpStatus(http.statusCode)
        }

        let release = try JSONDecoder().decode(GitHubReleaseDTO.self, from: data)
        guard let info = Self.extractReleaseInfo(from: release) else {
            throw UpdateServiceError.missingZipAsset
        }

        if AppVersion(release.tagName) > AppVersion(currentVersion) {
            return .available(info)
        }
        return .upToDate(current: currentVersion)
    }

    public static func extractReleaseInfo(from release: GitHubReleaseDTO) -> UpdateReleaseInfo? {
        guard let htmlURL = URL(string: release.htmlUrl) else { return nil }
        let zipAsset = release.assets.first(where: { $0.name == preferredZipName })
            ?? release.assets.first(where: { $0.name.lowercased().hasSuffix(".zip") })
        guard let zipAsset, let zipURL = URL(string: zipAsset.browserDownloadUrl) else {
            return nil
        }

        let checksumsAsset = release.assets.first(where: { $0.name == checksumsFileName })
        let checksumsURL = checksumsAsset.flatMap { URL(string: $0.browserDownloadUrl) }
        let version = AppVersion(release.tagName).raw

        return UpdateReleaseInfo(
            version: version,
            tagName: release.tagName,
            notes: (release.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            htmlURL: htmlURL,
            zipURL: zipURL,
            zipFileName: zipAsset.name,
            checksumsURL: checksumsURL,
            publishedAt: DateFormatting.parseUTC(release.publishedAt)
        )
    }

    public func fetchExpectedSHA256(from checksumsURL: URL, forFileName fileName: String) async throws -> String? {
        var request = URLRequest(url: checksumsURL)
        request.setValue("GraciaMonitor", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw UpdateServiceError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UpdateServiceError.invalidResponse
        }

        let text = String(data: data, encoding: .utf8) ?? ""
        let map = ChecksumParser.parse(text)
        return map[fileName]
    }
}
