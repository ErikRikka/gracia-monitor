import SwiftUI
import WebKit
import GraciaMonitorCore

private final class LoginSheetState: ObservableObject {
    @Published var statusText: String
    @Published var clearTrigger = 0
    @Published var isCapturing = false

    init(language: ResolvedLanguage) {
        self.statusText = language == .ru
            ? "Войдите в аккаунт gracia.ai — сессия сохранится в Keychain"
            : "Sign in to gracia.ai — your session will be saved in Keychain"
    }
}

struct LoginSheetView: View {
    let language: ResolvedLanguage
    let onComplete: ([String: String]) -> Void
    let onCancel: () -> Void

    @StateObject private var state: LoginSheetState

    init(
        language: ResolvedLanguage,
        onComplete: @escaping ([String: String]) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.language = language
        self.onComplete = onComplete
        self.onCancel = onCancel
        self._state = StateObject(wrappedValue: LoginSheetState(language: language))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(language == .ru ? "Вход в Gracia" : "Sign In to Gracia")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.textPrimary)
                    Text(state.statusText)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textSecondary)
                }

                Spacer()

                Button(language == .ru ? "Очистить куки" : "Clear Cookies") {
                    state.clearTrigger += 1
                    state.statusText = language == .ru
                        ? "Куки очищены. Выполните вход заново."
                        : "Cookies cleared. Please sign in again."
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button(language == .ru ? "Закрыть" : "Close") {
                    onCancel()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Theme.surface)

            Divider().overlay(Theme.border)

            GraciaLoginWebView(
                clearTrigger: state.clearTrigger,
                onCookiesCaptured: { cookies in
                    guard !state.isCapturing else { return }
                    state.isCapturing = true
                    state.statusText = language == .ru
                        ? "Сессия получена, проверяю доступ..."
                        : "Session captured, verifying access..."
                    onComplete(cookies)
                }
            )
            .frame(minWidth: 920, minHeight: 620)
        }
        .background(Theme.background)
        .frame(width: 960, height: 690)
    }
}

private struct GraciaLoginWebView: NSViewRepresentable {
    let clearTrigger: Int
    let onCookiesCaptured: ([String: String]) -> Void

    private static let loginURL = URL(string: "https://gracia.ai/creator-space/training")!

    func makeCoordinator() -> Coordinator {
        Coordinator(onCookiesCaptured: onCookiesCaptured)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        context.coordinator.attach(webView: webView)
        webView.load(URLRequest(url: Self.loginURL))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        if context.coordinator.lastClearTrigger != clearTrigger {
            context.coordinator.lastClearTrigger = clearTrigger
            context.coordinator.resetDelivered()
            let dataStore = nsView.configuration.websiteDataStore
            let types = WKWebsiteDataStore.allWebsiteDataTypes()
            dataStore.fetchDataRecords(ofTypes: types) { records in
                let graciaRecords = records.filter { $0.displayName.lowercased().contains("gracia") }
                dataStore.removeData(ofTypes: types, for: graciaRecords) {
                    DispatchQueue.main.async {
                        nsView.load(URLRequest(url: Self.loginURL))
                    }
                }
            }
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let onCookiesCaptured: ([String: String]) -> Void
        private weak var webView: WKWebView?
        private var timer: Timer?
        private var didDeliver = false
        var lastClearTrigger = 0

        init(onCookiesCaptured: @escaping ([String: String]) -> Void) {
            self.onCookiesCaptured = onCookiesCaptured
        }

        deinit {
            timer?.invalidate()
        }

        func attach(webView: WKWebView) {
            self.webView = webView
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
                self?.checkCookies()
            }
        }

        func resetDelivered() {
            didDeliver = false
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            checkCookies()
        }

        private func checkCookies() {
            guard !didDeliver, let store = webView?.configuration.websiteDataStore.httpCookieStore else {
                return
            }

            store.getAllCookies { [weak self] allCookies in
                guard let self, !self.didDeliver else { return }

                var graciaCookies: [String: String] = [:]
                for cookie in allCookies {
                    let domain = cookie.domain.lowercased()
                    guard domain.hasSuffix("gracia.ai") else { continue }
                    guard !cookie.value.isEmpty else { continue }
                    graciaCookies[cookie.name] = cookie.value
                }

                let hasAccess = graciaCookies["accessToken"] != nil
                let hasRefresh = graciaCookies["refreshToken"] != nil
                guard hasAccess || hasRefresh else { return }

                self.didDeliver = true
                self.timer?.invalidate()
                DispatchQueue.main.async {
                    self.onCookiesCaptured(graciaCookies)
                }
            }
        }
    }
}
