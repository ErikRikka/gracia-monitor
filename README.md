# Gracia Monitor

Native macOS app (SwiftUI main window + menu bar) for fast read-only monitoring of active Gracia Orchestrator training segments and alerts.

Нативное macOS-приложение (SwiftUI: основное окно + menu bar) для быстрого read-only мониторинга активных тренировочных сегментов и ошибок в Gracia Orchestrator.

## Install / Установка

1. Download the latest `.dmg` from [Releases](https://github.com/ErikRikka/gracia-monitor/releases/latest).
2. Open the `.dmg` and drag **Gracia Monitor** into **Applications**.
3. First launch (ad-hoc signed app without Apple Developer notarization):
   - Either open **System Settings -> Privacy & Security -> Open Anyway**,
   - Or run once in Terminal:
     ```bash
     xattr -cr "/Applications/Gracia Monitor.app"
     ```
4. Launch **Gracia Monitor** from Applications or Spotlight and sign in with your own `gracia.ai` account inside the built-in login window. Session cookies are stored locally in `~/Library/Application Support/Gracia Monitor/session.json` (`0600` permissions) so updates never trigger Keychain password prompts.

---

1. Скачайте свежий `.dmg` со страницы [Releases](https://github.com/ErikRikka/gracia-monitor/releases/latest).
2. Откройте `.dmg` и перетащите **Gracia Monitor** в папку **Applications**.
3. Первый запуск (приложение подписано ad-hoc без нотаризации Apple):
   - Откройте **Системные настройки -> Конфиденциальность и безопасность -> Всё равно открыть**,
   - Либо один раз выполните в Терминале:
     ```bash
     xattr -cr "/Applications/Gracia Monitor.app"
     ```
4. Запустите **Gracia Monitor** из Applications или Spotlight и войдите в свой аккаунт `gracia.ai` через встроенное окно. Куки сессии хранятся только локально в `~/Library/Application Support/Gracia Monitor/session.json` (права `0600`), поэтому после обновлений macOS не запрашивает пароль Keychain.

## Features / Возможности

- Read-only monitoring via `https://market.gracia.ai` (no write operations, no internal URLs).
- Embedded `WKWebView` sign-in with private local session storage (`0600`) and automatic single-flight session refresh on `401` / `403`.
- Auto-refresh every 15 / 20 / 30 seconds (or paused) plus manual refresh.
- Views: `Monitor` (`Cmd+1`, telemetry table + cards layout with `Active & Attention` focus strip) and `Alerts` (`Cmd+2`, recent failures, failed chunks, and stalled runs with `Dismiss all`).
- Filters: Only mine, Cancelled, custom searchable group picker, status legend pills, search across names, alignments, comments, and local notes.
- Local dismiss (`x` / context menu) with auto-resurface when status or `updatedAt` changes, `Hidden N` restore popover, and automatic 48h stale-failure muting.
- Configurable `Stalled` threshold (`45m / 2h / 6h`) with human-readable durations (`21h` / `2d`) and live-above-stalled group sorting.
- Retry-aware chunk deduplication (`retryRootSegmentId` / `attemptNumber`) and effective parent status detection.
- Optional per-card local notes with amber border (`UserDefaults`).
- Organization name and credits (`Available` / `Held`) in the header and menu bar popover.
- Monochrome macOS template menu bar icon (with corner alert dot) and compact status popover with clickable filters and chunk spark bars.
- Native macOS notifications only on transitions to `FAILED` or `SUCCESSFUL`.
- Clicking any row, card, or notification opens the segment / dataset / alignment / group in Google Chrome (falls back to default browser).
- Switchable UI language: Auto (system), Russian, English.

## Over-the-Air Updates / Обновления по воздуху

The app checks [GitHub Releases](https://github.com/ErikRikka/gracia-monitor/releases/latest) automatically on launch and every 6 hours, or manually via **Gracia Monitor -> Check for Updates...** (or the gear/user menu).

When an update is available, clicking **Update** downloads `Gracia-Monitor-macos-universal.zip`, verifies its SHA-256 checksum against `checksums.txt` and its code signature, swaps the `.app` bundle in place, and relaunches. Session cookies stay intact across updates without Keychain password prompts.

## Build & Release / Сборка и релиз

Requirements: macOS 14+, Swift CommandLineTools (full `Xcode.app` is not required).

```bash
swift test
chmod +x scripts/build-app.sh scripts/install-local.sh scripts/release.sh
./scripts/build-app.sh
./scripts/install-local.sh
```

Publish a new version (versioning: major `+1`, feature `+0.1`, fix `+0.01`):

```bash
# commit changes first, then:
./scripts/release.sh 1.3
```

This updates `VERSION`, runs `swift test`, builds the universal `.app` / `.dmg` / OTA `.zip` / `checksums.txt`, tags `v1.3`, pushes to GitHub, and creates the GitHub Release so all colleagues receive the update automatically.
