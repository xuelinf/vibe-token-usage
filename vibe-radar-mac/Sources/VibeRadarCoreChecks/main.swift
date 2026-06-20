import Foundation
import ImageIO
import VibeRadarCore

func expect<T: Equatable>(_ actual: T, _ expected: T, _ message: String) {
    guard actual == expected else {
        fputs("Check failed: \(message). Expected \(expected), got \(actual)\n", stderr)
        exit(1)
    }
}

func checkDecodesCollectorSnapshotAndFormatsTodayTokens() throws {
    let json = """
    {
      "version": 1,
      "generated_at": "2026-06-19T08:00:00.000Z",
      "today": {
        "date": "2026-06-19",
        "total_tokens": 15613512,
        "gpt_codex_tokens": 15486406,
        "claude_code_tokens": 127106
      },
      "accounts": {
        "gpt_codex": {
          "label": "GPT Codex",
          "total_tokens": 22736032,
          "daily_usage": {
            "2026-06-18": { "total_tokens": 2000 },
            "2026-06-19": { "total_tokens": 15486406 }
          },
          "quota": {
            "primary": {
              "used_percent": 9,
              "remaining_percent": 91,
              "window_minutes": 300,
              "resets_at": "2026-06-19T08:43:41.000Z"
            },
            "secondary": {
              "used_percent": 9,
              "remaining_percent": 91,
              "window_minutes": 10080,
              "resets_at": "2026-06-24T21:18:44.000Z"
            }
          },
          "event_count": 12,
          "collector": "codex-jsonl-token-count"
        },
        "claude_code": {
          "label": "Claude Code",
          "total_tokens": 1562957,
          "daily_usage": {
            "2026-06-18": { "total_tokens": 800 },
            "2026-06-19": { "total_tokens": 127106 }
          },
          "quota": {
            "session": {
              "label": "Current session",
              "used_percent": 1,
              "remaining_percent": 99,
              "resets_text": "Jun 19 at 5:09pm (Asia/Shanghai)"
            },
            "week_all_models": {
              "label": "Current week (all models)",
              "used_percent": 2,
              "remaining_percent": 98,
              "resets_text": "Jun 22 at 5:59pm (Asia/Shanghai)"
            }
          },
          "record_count": 41,
          "duplicate_count": 2,
          "collector": "claude-project-jsonl-message-usage"
        }
      }
    }
    """.data(using: .utf8)!

    let snapshot = try UsageSnapshot.decode(from: json)

    expect(snapshot.generatedAt, "2026-06-19T08:00:00.000Z", "generatedAt")
    expect(snapshot.today.totalTokens, 15_613_512, "today total tokens")
    expect(snapshot.accounts.gptCodex.quota?["primary"]?.usedPercent, 9, "GPT primary quota")
    expect(snapshot.accounts.claudeCode.quota?["week_all_models"]?.remainingPercent, 98, "Claude weekly quota")
    expect(TokenFormatter.compact(15_613_512), "15.6M", "compact millions")
    expect(TokenFormatter.compact(127_106), "127.1K", "compact thousands")
    expect(TokenFormatter.chineseCompact(24_440_891), "2444.1万", "Chinese ten-thousands")
    expect(TokenFormatter.chineseCompact(127_106), "12.7万", "Chinese smaller ten-thousands")
    expect(TokenFormatter.chineseCompact(100_000_000), "1亿", "Chinese hundred-million goal")
}

func checkBuildsMonthUsageRowsByCombiningAccounts() {
    let snapshot = UsageSnapshot(
        version: 1,
        generatedAt: "2026-06-19T08:00:00.000Z",
        today: TodayUsage(date: "2026-06-19", totalTokens: 60, gptCodexTokens: 40, claudeCodeTokens: 20),
        accounts: UsageAccounts(
            gptCodex: AccountUsage(
                label: "GPT Codex",
                totalTokens: 100,
                dailyUsage: [
                    "2026-06-18": DailyUsage(totalTokens: 10),
                    "2026-06-19": DailyUsage(totalTokens: 40)
                ],
                quota: nil,
                collector: "codex"
            ),
            claudeCode: AccountUsage(
                label: "Claude Code",
                totalTokens: 60,
                dailyUsage: [
                    "2026-06-18": DailyUsage(totalTokens: 30),
                    "2026-06-19": DailyUsage(totalTokens: 20)
                ],
                quota: nil,
                collector: "claude"
            )
        )
    )

    let rows = MonthUsageBuilder.rows(from: snapshot)

    expect(rows.map(\.date), ["2026-06-18", "2026-06-19"], "month row dates")
    expect(rows.map(\.totalTokens), [40, 60], "month row totals")
    expect(rows.map(\.gptCodexTokens), [10, 40], "month row GPT totals")
    expect(rows.map(\.claudeCodeTokens), [30, 20], "month row Claude totals")
    expect(rows.last?.intensity, 1.0, "month row intensity")
}

func checkHomeAccountMetricsUseTodayTokensForPrimaryValues() {
    let snapshot = UsageSnapshot(
        version: 1,
        generatedAt: "2026-06-19T08:00:00.000Z",
        today: TodayUsage(date: "2026-06-19", totalTokens: 60, gptCodexTokens: 40, claudeCodeTokens: 20),
        accounts: UsageAccounts(
            gptCodex: AccountUsage(
                label: "GPT Codex",
                totalTokens: 100,
                dailyUsage: [:],
                quota: nil,
                collector: "codex"
            ),
            claudeCode: AccountUsage(
                label: "Claude Code",
                totalTokens: 60,
                dailyUsage: [:],
                quota: nil,
                collector: "claude"
            )
        )
    )

    let metrics = HomeAccountMetrics.build(from: snapshot)

    expect(metrics.gptCodex.primaryTokens, 40, "GPT card primary today tokens")
    expect(metrics.gptCodex.totalTokens, 100, "GPT card secondary cumulative tokens")
    expect(metrics.claudeCode.primaryTokens, 20, "Claude card primary today tokens")
    expect(metrics.claudeCode.totalTokens, 60, "Claude card secondary cumulative tokens")
}

func checkDailyGoalProgressUsesOneHundredMillionTokenTarget() {
    let snapshot = UsageSnapshot(
        version: 1,
        generatedAt: "2026-06-19T08:00:00.000Z",
        today: TodayUsage(date: "2026-06-19", totalTokens: 30_000_000, gptCodexTokens: 28_000_000, claudeCodeTokens: 2_000_000),
        accounts: UsageAccounts(
            gptCodex: AccountUsage(label: "GPT Codex", totalTokens: 100, dailyUsage: [:], quota: nil, collector: "codex"),
            claudeCode: AccountUsage(label: "Claude Code", totalTokens: 60, dailyUsage: [:], quota: nil, collector: "claude")
        )
    )

    let progress = DailyGoalProgress.build(from: snapshot)

    expect(progress.goalTokens, 100_000_000, "daily token goal")
    expect(progress.currentTokens, 30_000_000, "daily goal current tokens")
    expect(progress.percent, 30, "daily goal percent")
    expect(progress.progress, 0.3, "daily goal progress")
}

func checkMonthCellDescriptorsUseDominantProviderAndTotalIntensity() {
    let rows = [
        MonthUsageRow(date: "2026-06-17", totalTokens: 0, gptCodexTokens: 0, claudeCodeTokens: 0, intensity: 0),
        MonthUsageRow(date: "2026-06-18", totalTokens: 40, gptCodexTokens: 10, claudeCodeTokens: 30, intensity: 0),
        MonthUsageRow(date: "2026-06-19", totalTokens: 60, gptCodexTokens: 40, claudeCodeTokens: 20, intensity: 0)
    ]

    let cells = MonthCellDescriptorBuilder.cells(from: rows)

    expect(cells.map(\.dominantProvider), [.none, .claudeCode, .gptCodex], "dominant provider per day")
    expect(cells.map(\.intensity), [0.0, 2.0 / 3.0, 1.0], "cell intensity by total tokens")
}

func checkMonthViewFillsCurrentMonthMissingDaysWithZero() {
    let snapshot = UsageSnapshot(
        version: 1,
        generatedAt: "2026-06-19T08:00:00.000Z",
        today: TodayUsage(date: "2026-06-19", totalTokens: 60, gptCodexTokens: 40, claudeCodeTokens: 20),
        accounts: UsageAccounts(
            gptCodex: AccountUsage(
                label: "GPT Codex",
                totalTokens: 100,
                dailyUsage: [
                    "2026-06-19": DailyUsage(totalTokens: 40)
                ],
                quota: nil,
                collector: "codex"
            ),
            claudeCode: AccountUsage(
                label: "Claude Code",
                totalTokens: 60,
                dailyUsage: [
                    "2026-06-18": DailyUsage(totalTokens: 30),
                    "2026-06-19": DailyUsage(totalTokens: 20)
                ],
                quota: nil,
                collector: "claude"
            )
        )
    )

    let rows = MonthUsageBuilder.currentMonthRows(from: snapshot)

    expect(rows.count, 30, "June 2026 full month rows")
    expect(rows.first?.date, "2026-06-01", "month starts on first day")
    expect(rows.last?.date, "2026-06-30", "month ends on last day")
    expect(rows.first?.totalTokens, 0, "missing first day is zero")
    expect(rows[17].date, "2026-06-18", "filled previous data date")
    expect(rows[17].totalTokens, 30, "filled previous data total")
    expect(rows[18].date, "2026-06-19", "filled today date")
    expect(rows[18].totalTokens, 60, "filled today total")
}

func checkRecentTrailFillsThirtyDaysEndingToday() {
    let snapshot = UsageSnapshot(
        version: 1,
        generatedAt: "2026-06-19T08:00:00.000Z",
        today: TodayUsage(date: "2026-06-19", totalTokens: 60, gptCodexTokens: 40, claudeCodeTokens: 20),
        accounts: UsageAccounts(
            gptCodex: AccountUsage(
                label: "GPT Codex",
                totalTokens: 100,
                dailyUsage: [
                    "2026-05-21": DailyUsage(totalTokens: 11),
                    "2026-06-19": DailyUsage(totalTokens: 40)
                ],
                quota: nil,
                collector: "codex"
            ),
            claudeCode: AccountUsage(
                label: "Claude Code",
                totalTokens: 60,
                dailyUsage: [
                    "2026-06-18": DailyUsage(totalTokens: 30),
                    "2026-06-19": DailyUsage(totalTokens: 20)
                ],
                quota: nil,
                collector: "claude"
            )
        )
    )

    let rows = MonthUsageBuilder.recentDaysRows(from: snapshot, days: 30)

    expect(rows.count, 30, "recent trail contains thirty rows")
    expect(rows.first?.date, "2026-05-21", "recent trail starts 29 days before today")
    expect(rows.last?.date, "2026-06-19", "recent trail ends today")
    expect(rows.first?.totalTokens, 11, "recent trail fills known start date")
    expect(rows[28].date, "2026-06-18", "recent trail includes previous day")
    expect(rows[28].totalTokens, 30, "recent trail previous day total")
    expect(rows.last?.totalTokens, 60, "recent trail today total")
}

func checkRecentTrailCanRenderNinetyDays() {
    let snapshot = UsageSnapshot(
        version: 1,
        generatedAt: "2026-06-19T08:00:00.000Z",
        today: TodayUsage(date: "2026-06-19", totalTokens: 90, gptCodexTokens: 90, claudeCodeTokens: 0),
        accounts: UsageAccounts(
            gptCodex: AccountUsage(
                label: "GPT Codex",
                totalTokens: 90,
                dailyUsage: [
                    "2026-03-22": DailyUsage(totalTokens: 12),
                    "2026-06-01": DailyUsage(totalTokens: 30),
                    "2026-06-19": DailyUsage(totalTokens: 90)
                ],
                quota: nil,
                collector: "codex"
            ),
            claudeCode: AccountUsage(label: "Claude Code", totalTokens: 0, dailyUsage: [:], quota: nil, collector: "claude")
        )
    )

    let rows = MonthUsageBuilder.recentDaysRows(from: snapshot, days: VibeRadarLayout.recentUsageDays)

    expect(rows.count, 90, "recent trail contains ninety rows")
    expect(rows.first?.date, "2026-03-22", "ninety day trail starts 89 days before today")
    expect(rows[71].date, "2026-06-01", "ninety day trail contains month start")
    expect(rows[71].totalTokens, 30, "ninety day trail fills month start total")
    expect(rows.last?.date, "2026-06-19", "ninety day trail ends today")
}

func checkHourlyUsageRowsFillTwentyFourHoursAndIntensity() {
    let account = AccountUsage(
        label: "GPT Codex",
        totalTokens: 100,
        dailyUsage: [:],
        hourlyUsage: [
            "02": HourlyUsage(totalTokens: 25),
            "18": HourlyUsage(totalTokens: 75)
        ],
        quota: nil,
        collector: "codex"
    )

    let rows = HourlyUsageBuilder.rows(from: account)

    expect(rows.count, 24, "hourly rows cover all hours")
    expect(rows[0].hour, "00", "hourly rows start at midnight")
    expect(rows[2].totalTokens, 25, "hour 02 total")
    expect(rows[18].totalTokens, 75, "hour 18 total")
    expect(rows[18].intensity, 1.0, "max hour intensity")
    expect(rows[2].intensity, 1.0 / 3.0, "smaller hour intensity")
}

func checkPopoverLayoutUsesConfirmedPrototypeWidth() {
    expect(VibeRadarLayout.popoverWidth, 380, "popover width is narrow enough for a menu bar utility")
    expect(VibeRadarLayout.popoverHeight, 560, "popover height fits a compact menu bar utility")
    expect(VibeRadarLayout.monthCalendarColumns, 7, "month view uses a narrow calendar grid")
    expect(VibeRadarLayout.recentUsageDays, 90, "recent usage trail covers a longer self-use history")
    expect(VibeRadarLayout.recentUsageColumns, 15, "recent usage trail uses compact fixed columns")
    expect(VibeRadarLayout.autoRefreshSeconds, 600, "auto refresh runs every ten minutes")
}

func checkCalendarTooltipStaysInsideGridEdges() {
    let left = CalendarTooltipPosition.horizontalOffset(
        column: 0,
        columns: VibeRadarLayout.recentUsageColumns,
        cellWidth: VibeRadarLayout.recentUsageCellSize,
        spacing: VibeRadarLayout.recentUsageCellSpacing,
        tooltipWidth: VibeRadarLayout.calendarTooltipWidth,
        horizontalMargin: VibeRadarLayout.calendarTooltipMargin
    )
    let middle = CalendarTooltipPosition.horizontalOffset(
        column: 7,
        columns: VibeRadarLayout.recentUsageColumns,
        cellWidth: VibeRadarLayout.recentUsageCellSize,
        spacing: VibeRadarLayout.recentUsageCellSpacing,
        tooltipWidth: VibeRadarLayout.calendarTooltipWidth,
        horizontalMargin: VibeRadarLayout.calendarTooltipMargin
    )
    let right = CalendarTooltipPosition.horizontalOffset(
        column: 14,
        columns: VibeRadarLayout.recentUsageColumns,
        cellWidth: VibeRadarLayout.recentUsageCellSize,
        spacing: VibeRadarLayout.recentUsageCellSpacing,
        tooltipWidth: VibeRadarLayout.calendarTooltipWidth,
        horizontalMargin: VibeRadarLayout.calendarTooltipMargin
    )

    expect(left > 0, true, "left edge tooltip shifts inward")
    expect(middle, 0.0, "middle tooltip stays centered")
    expect(right < 0, true, "right edge tooltip shifts inward")
}

func checkAppIdentityUsesChineseNameAndGeneratedIcon() throws {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let infoURL = root.appendingPathComponent("Resources/Info.plist")
    let data = try Data(contentsOf: infoURL)
    guard let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
        fputs("Check failed: Info.plist is not a dictionary\n", stderr)
        exit(1)
    }

    expect(plist["CFBundleName"] as? String, "AI航行日记", "bundle name uses Chinese product name")
    expect(plist["CFBundleDisplayName"] as? String, "AI航行日记", "display name uses Chinese product name")
    expect(plist["CFBundleIconFile"] as? String, "AppIcon", "bundle icon points at generated app icon")
    expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("Resources/AppIcon.icns").path), true, "generated app icon exists")
    expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("Sources/VibeRadarApp/Resources/provider-chatgpt.png").path), true, "ChatGPT panel icon exists")
    expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("Sources/VibeRadarApp/Resources/provider-claude.png").path), true, "Claude panel icon exists")
    expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("Resources/dmg-background.png").path), true, "DMG install background exists")
}

func checkPackagedAssetLoaderAvoidsBundleModuleAssertion() throws {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let sourceURL = root.appendingPathComponent("Sources/VibeRadarApp/VibeAssets.swift")
    let source = try String(contentsOf: sourceURL, encoding: .utf8)

    expect(source.contains("Bundle.module"), false, "packaged asset loader avoids Bundle.module assertion")
}

func checkDMGBackgroundMatchesFinderWindowSize() throws {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let backgroundURL = root.appendingPathComponent("Resources/dmg-background.png")
    guard let source = CGImageSourceCreateWithURL(backgroundURL as CFURL, nil),
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = properties[kCGImagePropertyPixelWidth] as? Int,
          let height = properties[kCGImagePropertyPixelHeight] as? Int else {
        fputs("Check failed: could not read DMG background dimensions\n", stderr)
        exit(1)
    }

    expect(width, 640, "DMG background pixel width matches Finder window width")
    expect(height, 400, "DMG background pixel height matches Finder window height")
}

do {
    try checkDecodesCollectorSnapshotAndFormatsTodayTokens()
    checkBuildsMonthUsageRowsByCombiningAccounts()
    checkHomeAccountMetricsUseTodayTokensForPrimaryValues()
    checkDailyGoalProgressUsesOneHundredMillionTokenTarget()
    checkMonthCellDescriptorsUseDominantProviderAndTotalIntensity()
    checkMonthViewFillsCurrentMonthMissingDaysWithZero()
    checkRecentTrailFillsThirtyDaysEndingToday()
    checkRecentTrailCanRenderNinetyDays()
    checkHourlyUsageRowsFillTwentyFourHoursAndIntensity()
    checkPopoverLayoutUsesConfirmedPrototypeWidth()
    checkCalendarTooltipStaysInsideGridEdges()
    try checkAppIdentityUsesChineseNameAndGeneratedIcon()
    try checkPackagedAssetLoaderAvoidsBundleModuleAssertion()
    try checkDMGBackgroundMatchesFinderWindowSize()
    print("VibeRadarCoreChecks passed")
} catch {
    fputs("Check failed: \(error)\n", stderr)
    exit(1)
}
