import Foundation
import WebKit

@MainActor
enum WebKitCookieBridge {
    static func readGraciaCookies() async -> [String: String] {
        let store = WKWebsiteDataStore.default().httpCookieStore
        let allCookies = await store.allCookies()

        var graciaCookies: [String: String] = [:]
        for cookie in allCookies {
            let domain = cookie.domain.lowercased()
            guard domain.hasSuffix("gracia.ai") else { continue }
            guard !cookie.value.isEmpty else { continue }
            graciaCookies[cookie.name] = cookie.value
        }

        // Never import an orphaned refreshToken without a live accessToken
        guard graciaCookies["accessToken"] != nil else { return [:] }
        return graciaCookies
    }

    static func clearGraciaCookies(in dataStore: WKWebsiteDataStore? = nil) async {
        let resolvedStore = dataStore ?? .default()
        let cookieStore = resolvedStore.httpCookieStore
        let allCookies = await cookieStore.allCookies()
        for cookie in allCookies where cookie.domain.lowercased().hasSuffix("gracia.ai") {
            await cookieStore.deleteCookie(cookie)
        }

        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await resolvedStore.dataRecords(ofTypes: types)
        let graciaRecords = records.filter { $0.displayName.lowercased().contains("gracia") }
        guard !graciaRecords.isEmpty else { return }
        await resolvedStore.removeData(ofTypes: types, for: graciaRecords)
    }
}
