import SwiftUI
import WebKit
import GraciaMonitorCore

private final class LoginSheetState: ObservableObject {
    @Published var statusText: String
    @Published var clearTrigger = 0
    @Published var isCapturing = false

    init(language: ResolvedLanguage) {
        self.statusText = language == .ru
            ? "Войдите в свой аккаунт gracia.ai"
            : "Sign in to your gracia.ai account"
    }
}

struct LoginSheetView: View {
    let language: ResolvedLanguage
    var clearExistingSessionOnOpen: Bool = false
    let onComplete: ([String: String]) -> Void
    let onCancel: () -> Void

    @StateObject private var state: LoginSheetState

    init(
        language: ResolvedLanguage,
        clearExistingSessionOnOpen: Bool = false,
        onComplete: @escaping ([String: String]) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.language = language
        self.clearExistingSessionOnOpen = clearExistingSessionOnOpen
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
                clearExistingSessionOnOpen: clearExistingSessionOnOpen,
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
    let clearExistingSessionOnOpen: Bool
    let onCookiesCaptured: ([String: String]) -> Void

    private static let loginURL = URL(string: "https://gracia.ai/store")!

    func makeCoordinator() -> Coordinator {
        Coordinator(onCookiesCaptured: onCookiesCaptured)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator

        if clearExistingSessionOnOpen {
            Task { @MainActor in
                await WebKitCookieBridge.clearGraciaCookies(in: config.websiteDataStore)
                context.coordinator.attach(webView: webView)
                webView.load(URLRequest(url: Self.loginURL))
            }
        } else {
            context.coordinator.attach(webView: webView)
            webView.load(URLRequest(url: Self.loginURL))
        }
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        if context.coordinator.lastClearTrigger != clearTrigger {
            context.coordinator.lastClearTrigger = clearTrigger
            context.coordinator.resetDelivered()
            let dataStore = nsView.configuration.websiteDataStore
            Task { @MainActor in
                await WebKitCookieBridge.clearGraciaCookies(in: dataStore)
                nsView.load(URLRequest(url: Self.loginURL))
            }
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let onCookiesCaptured: ([String: String]) -> Void
        private weak var webView: WKWebView?
        private var timer: Timer?
        private var didDeliver = false
        private var didOpenLoginModal = false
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
            timer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
                self?.checkCookies()
                self?.ensureLoginModalOpen()
            }
        }

        func resetDelivered() {
            didDeliver = false
            didOpenLoginModal = false
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            checkCookies()
            ensureLoginModalOpen()
        }

        private func ensureLoginModalOpen() {
            guard !didDeliver, !didOpenLoginModal, let webView else { return }
            let js = """
            (() => {
              if (document.querySelector('input[type="password"]')) return 'open';
              const candidates = document.querySelectorAll('button, a, [role="button"]');
              for (const el of candidates) {
                const text = (el.textContent || '').replace(/\\s+/g, ' ').trim();
                if (/^log\\s*in(\\s+or\\s+sign\\s*up)?$/i.test(text) && el.offsetParent !== null) {
                  el.click();
                  return 'clicked';
                }
              }
              return 'waiting';
            })();
            """
            webView.evaluateJavaScript(js) { [weak self] result, _ in
                guard let self, let state = result as? String else { return }
                if state == "open" || state == "clicked" {
                    self.didOpenLoginModal = true
                }
            }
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

                // Require a live accessToken so an orphaned/revoked refreshToken never loops login
                guard graciaCookies["accessToken"] != nil else { return }

                self.didDeliver = true
                self.timer?.invalidate()
                DispatchQueue.main.async {
                    self.onCookiesCaptured(graciaCookies)
                }
            }
        }
    }
}
