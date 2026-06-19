import Foundation

public enum TokenFormatter {
    public static func compact(_ value: Int) -> String {
        let absolute = Double(abs(value))
        let sign = value < 0 ? "-" : ""

        if absolute >= 1_000_000 {
            return "\(sign)\(oneDecimal(absolute / 1_000_000))M"
        }

        if absolute >= 1_000 {
            return "\(sign)\(oneDecimal(absolute / 1_000))K"
        }

        return "\(value)"
    }

    public static func chineseCompact(_ value: Int) -> String {
        let absolute = Double(abs(value))
        let sign = value < 0 ? "-" : ""

        if absolute >= 100_000_000 {
            return "\(sign)\(trimmedDecimal(absolute / 100_000_000))亿"
        }

        if absolute >= 10_000 {
            return "\(sign)\(trimmedDecimal(absolute / 10_000))万"
        }

        return "\(value)"
    }

    private static func oneDecimal(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    private static func trimmedDecimal(_ value: Double) -> String {
        let text = oneDecimal(value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }
}

public struct MonthUsageRow: Equatable, Identifiable {
    public var id: String { date }
    public let date: String
    public let totalTokens: Int
    public let gptCodexTokens: Int
    public let claudeCodeTokens: Int
    public let intensity: Double

    public init(date: String, totalTokens: Int, gptCodexTokens: Int, claudeCodeTokens: Int, intensity: Double) {
        self.date = date
        self.totalTokens = totalTokens
        self.gptCodexTokens = gptCodexTokens
        self.claudeCodeTokens = claudeCodeTokens
        self.intensity = intensity
    }
}

public enum MonthUsageBuilder {
    public static func rows(from snapshot: UsageSnapshot) -> [MonthUsageRow] {
        let dates = Set(snapshot.accounts.gptCodex.dailyUsage.keys)
            .union(snapshot.accounts.claudeCode.dailyUsage.keys)
            .sorted()

        let rawRows = dates.map { date in
            let gpt = snapshot.accounts.gptCodex.dailyUsage[date]?.totalTokens ?? 0
            let claude = snapshot.accounts.claudeCode.dailyUsage[date]?.totalTokens ?? 0
            return (date: date, gpt: gpt, claude: claude, total: gpt + claude)
        }

        let maxTotal = max(rawRows.map(\.total).max() ?? 0, 1)

        return rawRows.map { row in
            MonthUsageRow(
                date: row.date,
                totalTokens: row.total,
                gptCodexTokens: row.gpt,
                claudeCodeTokens: row.claude,
                intensity: Double(row.total) / Double(maxTotal)
            )
        }
    }

    public static func currentMonthRows(from snapshot: UsageSnapshot) -> [MonthUsageRow] {
        guard let monthBounds = monthBounds(for: snapshot.today.date) else {
            return rows(from: snapshot)
        }

        let dateStrings = (1...monthBounds.daysInMonth).map {
            "\(monthBounds.year)-\(monthBounds.month)-\(String(format: "%02d", $0))"
        }

        let rawRows = dateStrings.map { date in
            let gpt = snapshot.accounts.gptCodex.dailyUsage[date]?.totalTokens ?? 0
            let claude = snapshot.accounts.claudeCode.dailyUsage[date]?.totalTokens ?? 0
            return (date: date, gpt: gpt, claude: claude, total: gpt + claude)
        }

        let maxTotal = max(rawRows.map(\.total).max() ?? 0, 1)

        return rawRows.map { row in
            MonthUsageRow(
                date: row.date,
                totalTokens: row.total,
                gptCodexTokens: row.gpt,
                claudeCodeTokens: row.claude,
                intensity: row.total <= 0 ? 0 : Double(row.total) / Double(maxTotal)
            )
        }
    }

    public static func recentDaysRows(from snapshot: UsageSnapshot, days: Int = 30) -> [MonthUsageRow] {
        guard let today = dayFormatter.date(from: snapshot.today.date) else {
            return rows(from: snapshot)
        }

        let safeDays = max(days, 1)
        let calendar = Calendar(identifier: .gregorian)
        let dates = (0..<safeDays).compactMap { offset in
            calendar.date(byAdding: .day, value: -(safeDays - 1 - offset), to: today)
        }

        let rawRows = dates.map { date in
            let dateString = dayFormatter.string(from: date)
            let gpt = snapshot.accounts.gptCodex.dailyUsage[dateString]?.totalTokens ?? 0
            let claude = snapshot.accounts.claudeCode.dailyUsage[dateString]?.totalTokens ?? 0
            return (date: dateString, gpt: gpt, claude: claude, total: gpt + claude)
        }

        let maxTotal = max(rawRows.map(\.total).max() ?? 0, 1)

        return rawRows.map { row in
            MonthUsageRow(
                date: row.date,
                totalTokens: row.total,
                gptCodexTokens: row.gpt,
                claudeCodeTokens: row.claude,
                intensity: row.total <= 0 ? 0 : Double(row.total) / Double(maxTotal)
            )
        }
    }

    private static func monthBounds(for dateString: String) -> (year: String, month: String, daysInMonth: Int)? {
        guard let date = dayFormatter.date(from: dateString),
              let range = dayFormatter.calendar.range(of: .day, in: .month, for: date)
        else {
            return nil
        }

        let components = dayFormatter.calendar.dateComponents([.year, .month], from: date)
        guard let year = components.year, let month = components.month else {
            return nil
        }

        return (
            year: String(format: "%04d", year),
            month: String(format: "%02d", month),
            daysInMonth: range.count
        )
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

public struct DailyGoalProgress: Equatable {
    public let currentTokens: Int
    public let goalTokens: Int
    public let progress: Double
    public let percent: Int

    public init(currentTokens: Int, goalTokens: Int, progress: Double, percent: Int) {
        self.currentTokens = currentTokens
        self.goalTokens = goalTokens
        self.progress = progress
        self.percent = percent
    }

    public static func build(
        from snapshot: UsageSnapshot,
        goalTokens: Int = VibeRadarLayout.dailyTokenGoal
    ) -> DailyGoalProgress {
        let safeGoal = max(goalTokens, 1)
        let rawProgress = Double(snapshot.today.totalTokens) / Double(safeGoal)
        let clampedProgress = min(max(rawProgress, 0), 1)

        return DailyGoalProgress(
            currentTokens: snapshot.today.totalTokens,
            goalTokens: safeGoal,
            progress: clampedProgress,
            percent: Int((rawProgress * 100).rounded())
        )
    }
}

public enum DominantProvider: Equatable {
    case gptCodex
    case claudeCode
    case none
}

public struct MonthCellDescriptor: Equatable, Identifiable {
    public var id: String { row.id }
    public let row: MonthUsageRow
    public let dominantProvider: DominantProvider
    public let intensity: Double

    public init(row: MonthUsageRow, dominantProvider: DominantProvider, intensity: Double) {
        self.row = row
        self.dominantProvider = dominantProvider
        self.intensity = intensity
    }
}

public enum MonthCellDescriptorBuilder {
    public static func cells(from rows: [MonthUsageRow]) -> [MonthCellDescriptor] {
        let maxTotal = max(rows.map(\.totalTokens).max() ?? 0, 1)

        return rows.map { row in
            MonthCellDescriptor(
                row: row,
                dominantProvider: dominantProvider(for: row),
                intensity: row.totalTokens <= 0 ? 0 : Double(row.totalTokens) / Double(maxTotal)
            )
        }
    }

    private static func dominantProvider(for row: MonthUsageRow) -> DominantProvider {
        if row.totalTokens <= 0 {
            return .none
        }

        return row.claudeCodeTokens > row.gptCodexTokens ? .claudeCode : .gptCodex
    }
}

public struct HourlyUsageRow: Equatable, Identifiable {
    public var id: String { hour }
    public let hour: String
    public let totalTokens: Int
    public let intensity: Double

    public init(hour: String, totalTokens: Int, intensity: Double) {
        self.hour = hour
        self.totalTokens = totalTokens
        self.intensity = intensity
    }
}

public enum HourlyUsageBuilder {
    public static func rows(from account: AccountUsage) -> [HourlyUsageRow] {
        let rawRows = (0..<24).map { hour in
            let hourString = String(format: "%02d", hour)
            return (hour: hourString, total: account.hourlyUsage?[hourString]?.totalTokens ?? 0)
        }
        let maxTotal = max(rawRows.map(\.total).max() ?? 0, 1)

        return rawRows.map { row in
            HourlyUsageRow(
                hour: row.hour,
                totalTokens: row.total,
                intensity: row.total <= 0 ? 0 : Double(row.total) / Double(maxTotal)
            )
        }
    }
}

public enum CalendarTooltipPosition {
    public static func horizontalOffset(
        column: Int,
        columns: Int,
        cellWidth: Double,
        spacing: Double,
        tooltipWidth: Double,
        horizontalMargin: Double
    ) -> Double {
        let safeColumns = max(columns, 1)
        let clampedColumn = min(max(column, 0), safeColumns - 1)
        let gridWidth = Double(safeColumns) * cellWidth + Double(safeColumns - 1) * spacing
        let anchorCenter = Double(clampedColumn) * (cellWidth + spacing) + cellWidth / 2
        let halfTooltip = tooltipWidth / 2
        let minimumCenter = horizontalMargin + halfTooltip
        let maximumCenter = max(minimumCenter, gridWidth - horizontalMargin - halfTooltip)
        let clampedCenter = min(max(anchorCenter, minimumCenter), maximumCenter)

        return clampedCenter - anchorCenter
    }
}

public struct HomeAccountMetric: Equatable {
    public let primaryTokens: Int
    public let totalTokens: Int

    public init(primaryTokens: Int, totalTokens: Int) {
        self.primaryTokens = primaryTokens
        self.totalTokens = totalTokens
    }
}

public struct HomeAccountMetrics: Equatable {
    public let gptCodex: HomeAccountMetric
    public let claudeCode: HomeAccountMetric

    public init(gptCodex: HomeAccountMetric, claudeCode: HomeAccountMetric) {
        self.gptCodex = gptCodex
        self.claudeCode = claudeCode
    }

    public static func build(from snapshot: UsageSnapshot) -> HomeAccountMetrics {
        HomeAccountMetrics(
            gptCodex: HomeAccountMetric(
                primaryTokens: snapshot.today.gptCodexTokens,
                totalTokens: snapshot.accounts.gptCodex.totalTokens
            ),
            claudeCode: HomeAccountMetric(
                primaryTokens: snapshot.today.claudeCodeTokens,
                totalTokens: snapshot.accounts.claudeCode.totalTokens
            )
        )
    }
}
