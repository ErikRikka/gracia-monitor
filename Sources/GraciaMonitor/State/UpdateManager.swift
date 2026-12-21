import AppKit
import CryptoKit
import Foundation
import GraciaMonitorCore

enum UpdateUIStatus: Equatable {
    case idle
    case checking
    case upToDate(String)
    case available(UpdateReleaseInfo)
    case downloading(Double)
    case verifying
    case installing
    case failed(String, URL?)
}

@MainActor
final class UpdateManager: ObservableObject {
    @Published var status: UpdateUIStatus = .idle
    @Published var dismissedVersion: String?

    let currentVersion: String
    private let service: UpdateService
    private var periodicTask: Task<Void, Never>?
    private var started = false

    init(service: UpdateService = UpdateService()) {
        self.service = service
        let infoVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        self.currentVersion = (infoVersion?.isEmpty == false) ? infoVersion! : "1.0"
    }

    var availableRelease: UpdateReleaseInfo? {
        if case .available(let release) = status, release.version != dismissedVersion {
            return release
        }
        return nil
    }

    var shouldShowBanner: Bool {
        switch status {
        case .available(let release):
            return release.version != dismissedVersion
        case .downloading, .verifying, .installing, .failed:
            return true
        case .upToDate:
            return true
        case .idle, .checking:
            return false
        }
    }

    func startPeriodicChecks() {
        guard !started else { return }
        started = true
        periodicTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4 * 1_000_000_000)
            while !Task.isCancelled {
                await self?.checkSilently()
                try? await Task.sleep(nanoseconds: 6 * 3600 * 1_000_000_000)
            }
        }
    }

    func checkSilently() async {
        guard case .idle = status else { return }
        do {
            let result = try await service.checkForUpdates(currentVersion: currentVersion)
            if case .available(let release) = result {
                status = .available(release)
            }
        } catch {
            // Silent on background check
        }
    }

    func checkManually(language: ResolvedLanguage) async {
        switch status {
        case .checking, .downloading, .verifying, .installing:
            return
        default:
            break
        }

        status = .checking
        dismissedVersion = nil

        do {
            let result = try await service.checkForUpdates(currentVersion: currentVersion)
            switch result {
            case .upToDate(let current):
                status = .upToDate(current)
                Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 4 * 1_000_000_000)
                    if case .upToDate = self?.status {
                        self?.status = .idle
                    }
                }
            case .available(let release):
                status = .available(release)
            }
        } catch {
            let message = language == .ru
                ? "Не удалось проверить обновления: \(error.localizedDescription)"
                : "Failed to check for updates: \(error.localizedDescription)"
            status = .failed(message, UpdateService.releasesPageURL)
        }
    }

    func dismissBanner() {
        if case .available(let release) = status {
            dismissedVersion = release.version
        } else {
            status = .idle
        }
    }

    func installUpdate(_ release: UpdateReleaseInfo, language: ResolvedLanguage) async {
        let bundleURL = Bundle.main.bundleURL
        guard bundleURL.pathExtension == "app" else {
            BrowserOpener.open(release.htmlURL)
            status = .idle
            return
        }

        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("gracia-monitor-update-\(UUID().uuidString)")

        do {
            try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
            let zipPath = tempDir.appendingPathComponent(release.zipFileName)

            status = .downloading(0.05)
            try await downloadFile(from: release.zipURL, to: zipPath)

            status = .verifying
            let fileData = try Data(contentsOf: zipPath)
            let actualHash = SHA256.hash(data: fileData).map { String(format: "%02x", $0) }.joined()

            if let checksumsURL = release.checksumsURL {
                if let expectedHash = try await service.fetchExpectedSHA256(
                    from: checksumsURL,
                    forFileName: release.zipFileName
                ) {
                    guard actualHash == expectedHash.lowercased() else {
                        throw NSError(
                            domain: "GraciaMonitorUpdate",
                            code: 1,
                            userInfo: [
                                NSLocalizedDescriptionKey: language == .ru
                                    ? "Контрольная сумма SHA-256 не совпадает."
                                    : "SHA-256 checksum mismatch."
                            ]
                        )
                    }
                }
            }

            let stageDir = tempDir.appendingPathComponent("extracted")
            try fm.createDirectory(at: stageDir, withIntermediateDirectories: true)
            try runCommand("/usr/bin/ditto", ["-xk", zipPath.path, stageDir.path])

            let stagedApp = stageDir.appendingPathComponent("Gracia Monitor.app")
            let stagedBinary = stagedApp.appendingPathComponent("Contents/MacOS/GraciaMonitor")
            guard fm.fileExists(atPath: stagedBinary.path) else {
                throw NSError(
                    domain: "GraciaMonitorUpdate",
                    code: 2,
                    userInfo: [
                        NSLocalizedDescriptionKey: language == .ru
                            ? "В архиве не найден Gracia Monitor.app."
                            : "Gracia Monitor.app was not found inside the archive."
                    ]
                )
            }

            try runCommand("/usr/bin/codesign", ["--verify", "--deep", "--strict", stagedApp.path])

            status = .installing
            let backupApp = tempDir.appendingPathComponent("backup.app")
            let swapScript = tempDir.appendingPathComponent("install.sh")
            let pid = ProcessInfo.processInfo.processIdentifier

            let scriptContent = """
            #!/bin/sh
            set -e
            PID="\(pid)"
            TARGET="\(shellEscape(bundleURL.path))"
            STAGED="\(shellEscape(stagedApp.path))"
            BACKUP="\(shellEscape(backupApp.path))"
            TMPDIR_CLEAN="\(shellEscape(tempDir.path))"

            i=0
            while kill -0 "$PID" 2>/dev/null && [ "$i" -lt 60 ]; do
              sleep 0.25
              i=$((i + 1))
            done

            xattr -dr com.apple.quarantine "$STAGED" 2>/dev/null || true

            if [ -e "$BACKUP" ]; then
              rm -rf "$BACKUP"
            fi

            mv "$TARGET" "$BACKUP"
            if ! mv "$STAGED" "$TARGET"; then
              mv "$BACKUP" "$TARGET"
              exit 1
            fi

            rm -rf "$BACKUP"
            open "$TARGET"
            rm -rf "$TMPDIR_CLEAN"
            """
            try scriptContent.write(to: swapScript, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swapScript.path)

            let parentDir = bundleURL.deletingLastPathComponent().path
            if fm.isWritableFile(atPath: parentDir) {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/bin/sh")
                proc.arguments = [swapScript.path]
                proc.standardOutput = FileHandle.nullDevice
                proc.standardError = FileHandle.nullDevice
                try proc.run()
                NSApplication.shared.terminate(nil)
            } else {
                let osaCommand = "do shell script \"/bin/sh \(appleScriptEscape(swapScript.path))\" with administrator privileges"
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                proc.arguments = ["-e", osaCommand]
                try proc.run()
                proc.waitUntilExit()
                if proc.terminationStatus == 0 {
                    NSApplication.shared.terminate(nil)
                } else {
                    try? fm.removeItem(at: tempDir)
                    let msg = language == .ru
                        ? "Установка отменена. Можно скачать DMG вручную."
                        : "Installation cancelled. You can download the DMG manually."
                    status = .failed(msg, release.htmlURL)
                }
            }
        } catch {
            try? fm.removeItem(at: tempDir)
            let msg = language == .ru
                ? "Ошибка обновления: \(error.localizedDescription)"
                : "Update failed: \(error.localizedDescription)"
            status = .failed(msg, release.htmlURL)
        }
    }

    private func downloadFile(from url: URL, to destination: URL) async throws {
        var request = URLRequest(url: url)
        request.setValue("GraciaMonitor/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (asyncBytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UpdateServiceError.invalidResponse
        }

        let expectedLength = http.expectedContentLength
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        var buffer = Data()
        buffer.reserveCapacity(65_536)
        var received: Int64 = 0
        var lastReported: Double = 0

        for try await byte in asyncBytes {
            buffer.append(byte)
            received += 1
            if buffer.count >= 65_536 {
                try handle.write(contentsOf: buffer)
                buffer.removeAll(keepingCapacity: true)
                if expectedLength > 0 {
                    let progress = min(0.99, Double(received) / Double(expectedLength))
                    if progress - lastReported >= 0.03 {
                        lastReported = progress
                        status = .downloading(progress)
                    }
                }
            }
        }

        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer)
        }
        status = .downloading(1.0)
    }

    private func runCommand(_ executable: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let errorPipe = Pipe()
        process.standardError = errorPipe
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let errData = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw NSError(
                domain: "GraciaMonitorUpdate",
                code: Int(process.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: errText.isEmpty ? "Command failed (\(process.terminationStatus))" : errText]
            )
        }
    }

    private func shellEscape(_ value: String) -> String {
        value.replacingOccurrences(of: "\"", with: "\\\"")
    }

    private func appleScriptEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
