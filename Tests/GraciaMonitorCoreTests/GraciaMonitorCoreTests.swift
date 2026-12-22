import Foundation
import Testing
@testable import GraciaMonitorCore

@Suite("GraciaMonitorCore")
struct GraciaMonitorCoreTests {
    @Test("Parses UTC timestamp without Z suffix")
    func parseUTCWithoutZ() throws {
        let parsed = try #require(DateFormatting.parseUTC("2026-12-21T15:58:13.854863"))

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: parsed)
        #expect(components.year == 2026)
        #expect(components.month == 12)
        #expect(components.day == 21)
        #expect(components.hour == 15)
        #expect(components.minute == 58)
        #expect(components.second == 13)
    }

    @Test("Parses UTC timestamp variants")
    func parseUTCVariants() {
        #expect(DateFormatting.parseUTC("2026-12-21T15:58:13Z") != nil)
        #expect(DateFormatting.parseUTC("2026-12-21T15:58:13.123Z") != nil)
        #expect(DateFormatting.parseUTC("") == nil)
        #expect(DateFormatting.parseUTC(nil) == nil)
    }

    @Test("Formats frame ranges without :1 stride")
    func frameRangeFormatting() {
        #expect(DateFormatting.formatFrameRange(start: 600, end: 620, stride: 2) == "600-620:2")
        #expect(DateFormatting.formatFrameRange(start: 140, end: 160, stride: 1) == "140-160")
        #expect(DateFormatting.formatFrameRange(start: 140, end: 160, stride: nil) == "140-160")
        #expect(DateFormatting.formatFrameRange(start: nil, end: 160, stride: 2) == "—")
    }

    @Test("Strips timestamp prefix from dataset names")
    func shortDatasetName() {
        #expect(
            DateFormatting.shortDatasetName("2026-12-17-195848 DEMO-LOOK1-T4") == "DEMO-LOOK1-T4"
        )
        #expect(
            DateFormatting.shortDatasetName("NoTimestampTake-T1") == "NoTimestampTake-T1"
        )
    }

    @Test("Deduplicates retried chunks picking successful attempt")
    func retryDeduplication() {
        let children: [ChildProgressDTO] = [
            ChildProgressDTO(id: "c1", rangeStart: 0, rangeEnd: 192, status: "SUCCESSFUL"),
            ChildProgressDTO(id: "c2-fail", rangeStart: 192, rangeEnd: 384, status: "FAILED"),
            ChildProgressDTO(
                id: "c2-retry",
                rangeStart: 192,
                rangeEnd: 384,
                status: "SUCCESSFUL",
                retryRootSegmentId: "c2-fail",
                attemptNumber: 2
            ),
            ChildProgressDTO(id: "c3", rangeStart: 384, rangeEnd: 576, status: "IN_PROGRESS")
        ]

        let dto = TrainedSegmentDTO(
            id: "seg-1",
            status: "IN_PROGRESS",
            childrenCount: 3,
            childProgress: children
        )
        let summary = ChunkSummary.build(from: dto)

        #expect(summary.totalChunks == 3)
        #expect(summary.doneChunks == 2)
        #expect(summary.runningChunks == 1)
        #expect(summary.failedChunks == 0)
        #expect(summary.progressText == "2/3")
    }

    @Test("Treats QUEUED parent with active children as inProgress")
    func parentQueuedWithActiveChildren() {
        let dto = TrainedSegmentDTO(
            id: "seg-queued-parent",
            status: "QUEUED",
            dataset: DatasetRefDTO(
                id: "ds-1",
                name: "2026-12-20-120000 Sample-T1",
                datasetGroup: NamedRefDTO(id: "grp-1", name: "Sample Group")
            ),
            childrenCount: 2,
            childProgress: [
                ChildProgressDTO(id: "ch-1", rangeStart: 0, rangeEnd: 100, status: "IN_PROGRESS"),
                ChildProgressDTO(id: "ch-2", rangeStart: 100, rangeEnd: 200, status: "SUCCESSFUL")
            ]
        )

        let item = SegmentItem(dto: dto)
        #expect(item.status == .inProgress)
        #expect(item.chunks.doneChunks == 1)
        #expect(item.chunks.runningChunks == 1)
        #expect(item.shortDatasetName == "Sample-T1")
    }

    @Test("Adds warning when running parent has failed child chunks")
    func failedChildWarning() {
        let dto = TrainedSegmentDTO(
            id: "seg-warn",
            status: "IN_PROGRESS",
            childrenCount: 2,
            childProgress: [
                ChildProgressDTO(id: "ch-1", rangeStart: 0, rangeEnd: 100, status: "FAILED"),
                ChildProgressDTO(id: "ch-2", rangeStart: 100, rangeEnd: 200, status: "IN_PROGRESS")
            ]
        )

        let item = SegmentItem(dto: dto)
        #expect(item.status == .inProgress)
        #expect(item.autoWarning == "Упавших чанков: 1")
    }

    @Test("Decodes segments, filter-options array, and credits")
    func decodeAPIResponses() throws {
        let segmentsJSON = """
        {
          "list": [
            {
              "id": "seg-100",
              "status": "IN_PROGRESS",
              "dataset": {
                "id": "ds-100",
                "name": "2026-12-21-101010 Demo-Shot",
                "datasetGroup": { "id": "grp-100", "name": "Demo Group" }
              },
              "alignment": { "id": "al-100", "name": "refine_v1" },
              "creator": { "id": "u-1", "username": "demo_user" },
              "comment": "test :2",
              "rangeStart": 100,
              "rangeEnd": 200,
              "rangeStride": 2,
              "updatedAt": "2026-12-21T15:00:00.123456",
              "childrenCount": 0,
              "poolQueue": false
            }
          ],
          "total": 1
        }
        """.data(using: .utf8)!

        let decodedSegments = try JSONDecoder().decode(TrainedSegmentsPageDTO.self, from: segmentsJSON)
        #expect(decodedSegments.list.count == 1)
        #expect(decodedSegments.total == 1)
        #expect(decodedSegments.list[0].alignment?.name == "refine_v1")

        let filtersJSON = """
        [
          {
            "id": "grp-100",
            "name": "Demo Group",
            "datasets": [{ "id": "ds-100", "name": "Demo-Shot", "archived": false }]
          }
        ]
        """.data(using: .utf8)!

        let decodedFilters = try JSONDecoder().decode([DatasetGroupFilterOptionDTO].self, from: filtersJSON)
        #expect(decodedFilters.first?.datasets?.count == 1)

        let creditsJSON = """
        {
          "creditsBalance": 1200.5,
          "heldCreditsBalance": 450.0,
          "organization": { "id": "org-1", "name": "Demo Org" }
        }
        """.data(using: .utf8)!

        let decodedCredits = try JSONDecoder().decode(OrganizationCreditsDTO.self, from: creditsJSON)
        #expect(decodedCredits.creditsBalance == 1200.5)
        #expect(decodedCredits.heldCreditsBalance == 450.0)
    }

    @Test("Notifies only on transitions to FAILED or SUCCESSFUL after seed")
    func transitionDetectorRules() {
        let detector = TransitionDetector()

        let initialRunning = SegmentItem(dto: TrainedSegmentDTO(id: "s1", status: "IN_PROGRESS"))
        let initialSuccess = SegmentItem(dto: TrainedSegmentDTO(id: "s2", status: "SUCCESSFUL"))
        #expect(detector.process(segments: [initialRunning, initialSuccess]).isEmpty)
        #expect(detector.process(segments: [initialRunning, initialSuccess]).isEmpty)

        let nowSuccess = SegmentItem(dto: TrainedSegmentDTO(id: "s1", status: "SUCCESSFUL"))
        let events1 = detector.process(segments: [nowSuccess, initialSuccess])
        #expect(events1.count == 1)
        #expect(events1.first?.segment.id == "s1")
        #expect(events1.first?.newStatus == .successful)

        #expect(detector.process(segments: [nowSuccess, initialSuccess]).isEmpty)

        let newFailed = SegmentItem(dto: TrainedSegmentDTO(id: "s3", status: "FAILED"))
        let events2 = detector.process(segments: [nowSuccess, initialSuccess, newFailed])
        #expect(events2.count == 1)
        #expect(events2.first?.segment.id == "s3")
        #expect(events2.first?.newStatus == .failed)
    }

    @Test("Compares app versions using +1 / +0.1 / +0.01 rules")
    func appVersionComparison() {
        #expect(AppVersion("1.0") < AppVersion("1.1"))
        #expect(AppVersion("1.1") < AppVersion("1.11"))
        #expect(AppVersion("1.11") < AppVersion("1.2"))
        #expect(AppVersion("1.2") < AppVersion("2.0"))
        #expect(AppVersion("v1.0") == AppVersion("1.0"))
        #expect(AppVersion("1.0.0") == AppVersion("1.0"))
        #expect(AppVersion("1.0") < AppVersion("1.0.1"))
    }

    @Test("Decodes GitHub release DTO and matches OTA zip and checksum assets")
    func githubReleaseDecoding() throws {
        let json = """
        {
          "tag_name": "v1.1",
          "name": "Gracia Monitor v1.1",
          "body": "Improved filtering",
          "html_url": "https://github.com/ErikRikka/gracia-monitor/releases/tag/v1.1",
          "published_at": "2026-12-22T10:00:00Z",
          "draft": false,
          "prerelease": false,
          "assets": [
            {
              "name": "Gracia-Monitor-macos-universal.zip",
              "browser_download_url": "https://github.com/ErikRikka/gracia-monitor/releases/download/v1.1/Gracia-Monitor-macos-universal.zip",
              "size": 123456
            },
            {
              "name": "checksums.txt",
              "browser_download_url": "https://github.com/ErikRikka/gracia-monitor/releases/download/v1.1/checksums.txt",
              "size": 128
            }
          ]
        }
        """.data(using: .utf8)!

        let dto = try JSONDecoder().decode(GitHubReleaseDTO.self, from: json)
        let info = try #require(UpdateService.extractReleaseInfo(from: dto))
        #expect(info.version == "1.1")
        #expect(info.zipFileName == "Gracia-Monitor-macos-universal.zip")
        #expect(info.checksumsURL != nil)
        #expect(info.notes == "Improved filtering")
    }

    @Test("Parses SHA-256 checksums file")
    func checksumParsing() {
        let sampleHash = String(repeating: "a", count: 64)
        let text = """
        \(sampleHash)  Gracia-Monitor-macos-universal.zip
        invalid line
        \(sampleHash.uppercased()) *./Gracia-Monitor-1.0.dmg
        """
        let map = ChecksumParser.parse(text)
        #expect(map["Gracia-Monitor-macos-universal.zip"] == sampleHash)
        #expect(map["Gracia-Monitor-1.0.dmg"] == sampleHash)
        #expect(map.count == 2)
    }

    @Test("Provides RU and EN status titles")
    func localizationTitles() {
        #expect(EffectiveStatus.inProgress.title(in: .ru) == "В работе")
        #expect(EffectiveStatus.inProgress.title(in: .en) == "Running")
        #expect(EffectiveStatus.failed.title(in: .ru) == "Ошибка")
        #expect(EffectiveStatus.failed.title(in: .en) == "Failed")
        #expect(EffectiveStatus.successful.title(in: .en) == "Done")
    }

    @Test("Computes frame progress fraction for single-chunk segments")
    func frameProgressFraction() {
        let dto = TrainedSegmentDTO(
            id: "seg-fp",
            status: "IN_PROGRESS",
            rangeStart: 600,
            rangeEnd: 700,
            lastValidFrame: 668,
            childrenCount: 0
        )
        let item = SegmentItem(dto: dto)
        let fraction = item.frameProgressFraction
        #expect(fraction != nil)
        if let fraction {
            #expect(abs(fraction - 0.68) < 0.001)
        }

        let parallelDTO = TrainedSegmentDTO(
            id: "seg-par",
            status: "IN_PROGRESS",
            rangeStart: 0,
            rangeEnd: 200,
            lastValidFrame: 100,
            childrenCount: 2,
            childProgress: [
                ChildProgressDTO(id: "c1", rangeStart: 0, rangeEnd: 100, status: "SUCCESSFUL"),
                ChildProgressDTO(id: "c2", rangeStart: 100, rangeEnd: 200, status: "IN_PROGRESS")
            ]
        )
        #expect(SegmentItem(dto: parallelDTO).frameProgressFraction == nil)
    }

    @Test("Detects stalled running segments past threshold")
    func stalledDetection() throws {
        let base = try #require(DateFormatting.parseUTC("2026-12-21T16:00:00Z"))
        let runningStalled = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-stalled",
            status: "IN_PROGRESS",
            updatedAt: "2026-12-21T15:00:00"
        ))
        #expect(runningStalled.isStalled(now: base))
        #expect(runningStalled.stalledMinutes(now: base) == 60)
        #expect(L10n.autoWarning(for: runningStalled, in: .en, now: base) == "Stalled 1h")
        #expect(L10n.autoWarning(for: runningStalled, in: .ru, now: base) == "Завис 1 ч")

        let runningFresh = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-fresh",
            status: "IN_PROGRESS",
            updatedAt: "2026-12-21T15:45:00"
        ))
        #expect(!runningFresh.isStalled(now: base))
    }

    @Test("DismissedSegmentsStore persists and auto-resurfaces on status or updatedAt change")
    func dismissedSegmentsAutoResurface() {
        let suiteName = "com.erikrikka.gracia-monitor.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = DismissedSegmentsStore(defaults: defaults)
        let original = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-d1",
            status: "FAILED",
            updatedAt: "2026-12-18T14:41:00"
        ))
        let saved = store.dismiss(original)
        #expect(saved["seg-d1"]?.matches(original) == true)

        let reloaded = store.loadAll()
        #expect(reloaded["seg-d1"]?.matches(original) == true)

        let updatedTime = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-d1",
            status: "FAILED",
            updatedAt: "2026-12-22T01:00:00"
        ))
        #expect(reloaded["seg-d1"]?.matches(updatedTime) == false)

        let updatedStatus = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-d1",
            status: "IN_PROGRESS",
            updatedAt: "2026-12-18T14:41:00"
        ))
        #expect(reloaded["seg-d1"]?.matches(updatedStatus) == false)

        let afterRestore = store.restore(segmentId: "seg-d1")
        #expect(afterRestore.isEmpty)
    }

    @Test("Detects stale failures older than 48 hours")
    func staleFailureDetection() throws {
        let base = try #require(DateFormatting.parseUTC("2026-12-22T12:00:00Z"))
        let recentFail = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-rf",
            status: "FAILED",
            updatedAt: "2026-12-21T12:00:00"
        ))
        let staleFail = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-sf",
            status: "FAILED",
            updatedAt: "2026-12-20T11:59:00"
        ))
        let oldRunning = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-or",
            status: "IN_PROGRESS",
            updatedAt: "2026-12-18T00:00:00"
        ))
        #expect(!recentFail.isStaleFailure(now: base))
        #expect(staleFail.isStaleFailure(now: base))
        #expect(!oldRunning.isStaleFailure(now: base))
    }

    @Test("Formats stalled durations in minutes, hours, and days")
    func stalledWarningFormatting() {
        #expect(L10n.stalledWarning(minutes: 45, in: .en) == "Stalled 45m")
        #expect(L10n.stalledWarning(minutes: 45, in: .ru) == "Завис 45 мин")
        #expect(L10n.stalledWarning(minutes: 1275, in: .en) == "Stalled 21h")
        #expect(L10n.stalledWarning(minutes: 1275, in: .ru) == "Завис 21 ч")
        #expect(L10n.stalledWarning(minutes: 3000, in: .en) == "Stalled 2d")
        #expect(L10n.stalledWarning(minutes: 3000, in: .ru) == "Завис 2 дн")
    }

    @Test("Respects custom stalledThresholdSeconds in autoWarning")
    func customStalledThreshold() throws {
        let base = try #require(DateFormatting.parseUTC("2026-12-22T16:00:00Z"))
        let running90m = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-90m",
            status: "IN_PROGRESS",
            updatedAt: "2026-12-22T14:30:00"
        ))
        #expect(L10n.autoWarning(for: running90m, in: .en, now: base, stalledThresholdSeconds: 45 * 60) == "Stalled 1h")
        #expect(L10n.autoWarning(for: running90m, in: .en, now: base, stalledThresholdSeconds: 120 * 60) == nil)
    }

    @Test("FileCookieStore saves with 0600 permissions, loads, and clears")
    func fileCookieStorePermissionsAndLifecycle() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("gracia-monitor-tests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("Gracia Monitor", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir.deletingLastPathComponent()) }

        let fileURL = tempDir.appendingPathComponent("session.json")
        let store = FileCookieStore(fileURL: fileURL)

        #expect(store.loadCookies().isEmpty)

        let expected = ["accessToken": "tok-abc", "refreshToken": "ref-xyz"]
        try store.saveCookies(expected)
        #expect(store.loadCookies() == expected)

        let dirAttrs = try FileManager.default.attributesOfItem(atPath: tempDir.path)
        let fileAttrs = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let dirPerm = (dirAttrs[.posixPermissions] as? NSNumber)?.intValue
        let filePerm = (fileAttrs[.posixPermissions] as? NSNumber)?.intValue
        #expect(dirPerm == 0o700)
        #expect(filePerm == 0o600)

        store.clearCookies()
        #expect(store.loadCookies().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test("Compares 3-part patch versions accurately")
    func threePartVersionComparison() {
        #expect(AppVersion("1.4.1") > AppVersion("1.4"))
        #expect(AppVersion("1.4.1") < AppVersion("1.5"))
        #expect(AppVersion("1.4.2") > AppVersion("1.4.1"))
        #expect(AppVersion("1.4.0") == AppVersion("1.4"))
    }

    @Test("Formats elapsed and ETA durations in EN and RU")
    func durationFormatting() {
        #expect(DateFormatting.formatElapsed(30, language: .en) == "<1m")
        #expect(DateFormatting.formatElapsed(30, language: .ru) == "<1м")
        #expect(DateFormatting.formatElapsed(42 * 60, language: .en) == "42m")
        #expect(DateFormatting.formatElapsed(42 * 60, language: .ru) == "42м")
        #expect(DateFormatting.formatElapsed(2 * 3600 + 15 * 60, language: .en) == "2h 15m")
        #expect(DateFormatting.formatElapsed(2 * 3600, language: .ru) == "2ч")

        #expect(DateFormatting.formatETA(20, language: .en) == "~1m")
        #expect(DateFormatting.formatETA(18 * 60, language: .en) == "~18m")
        #expect(DateFormatting.formatETA(18 * 60, language: .ru) == "~18м")
        #expect(DateFormatting.formatETA(90 * 60, language: .en) == "~1h 30m")
        #expect(DateFormatting.formatETA(120 * 60, language: .ru) == "~2ч")
    }

    @Test("RunTelemetryTracker returns real-velocity ETA only when frame progress is observed")
    func telemetryTrackerBehavior() throws {
        let tracker = RunTelemetryTracker()
        let t0 = try #require(DateFormatting.parseUTC("2026-12-22T10:00:00Z"))

        let queued = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-1",
            status: "QUEUED",
            rangeStart: 0,
            rangeEnd: 1000,
            childrenCount: 1,
            childProgress: [
                ChildProgressDTO(id: "c1", rangeStart: 0, rangeEnd: 1000, status: "QUEUED", lastValidFrame: 0)
            ],
            createdAt: "2026-12-22T09:50:00",
            updatedAt: "2026-12-22T09:59:00"
        ))
        tracker.ingest(segments: [queued], now: t0)
        let queuedTiming = tracker.timing(for: queued, now: t0)
        #expect(queuedTiming.elapsedSeconds == nil)
        #expect(queuedTiming.etaSeconds == nil)

        // Transition queued -> inProgress records exact start time; zero frame movement -> no ETA
        let t1 = t0.addingTimeInterval(60)
        let runningStart = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-1",
            status: "IN_PROGRESS",
            rangeStart: 0,
            rangeEnd: 1000,
            childrenCount: 1,
            childProgress: [
                ChildProgressDTO(id: "c1", rangeStart: 0, rangeEnd: 1000, status: "IN_PROGRESS", lastValidFrame: 0)
            ],
            createdAt: "2026-12-22T09:50:00",
            updatedAt: "2026-12-22T10:01:00"
        ))
        tracker.ingest(segments: [runningStart], now: t1)
        let startTiming = tracker.timing(for: runningStart, now: t1)
        #expect(startTiming.elapsedSeconds == 0)
        #expect(startTiming.etaSeconds == nil)

        // Movement observed too quickly (20s < 45s) -> still no ETA
        let t2 = t1.addingTimeInterval(20)
        let runningFast = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-1",
            status: "IN_PROGRESS",
            rangeStart: 0,
            rangeEnd: 1000,
            childrenCount: 1,
            childProgress: [
                ChildProgressDTO(id: "c1", rangeStart: 0, rangeEnd: 1000, status: "IN_PROGRESS", lastValidFrame: 100)
            ],
            createdAt: "2026-12-22T09:50:00",
            updatedAt: "2026-12-22T10:01:20"
        ))
        tracker.ingest(segments: [runningFast], now: t2)
        let tooSoonTiming = tracker.timing(for: runningFast, now: t2)
        #expect(tooSoonTiming.elapsedSeconds == 20)
        #expect(tooSoonTiming.etaSeconds == nil)

        // 200 frames in 100s -> rate 2 frames/s -> 800 remaining -> ETA 400s
        let t3 = t1.addingTimeInterval(100)
        let runningSteady = SegmentItem(dto: TrainedSegmentDTO(
            id: "seg-1",
            status: "IN_PROGRESS",
            rangeStart: 0,
            rangeEnd: 1000,
            childrenCount: 1,
            childProgress: [
                ChildProgressDTO(id: "c1", rangeStart: 0, rangeEnd: 1000, status: "IN_PROGRESS", lastValidFrame: 200)
            ],
            createdAt: "2026-12-22T09:50:00",
            updatedAt: "2026-12-22T10:02:40"
        ))
        tracker.ingest(segments: [runningSteady], now: t3)
        let steadyTiming = tracker.timing(for: runningSteady, now: t3)
        #expect(steadyTiming.elapsedSeconds == 100)
        #expect(steadyTiming.etaSeconds == 400)

        // If stalled, ETA must be suppressed
        let tStalled = t3.addingTimeInterval(46 * 60)
        let stalledTiming = tracker.timing(for: runningSteady, now: tStalled, stalledThresholdSeconds: 45 * 60)
        #expect(stalledTiming.etaSeconds == nil)
    }
}
