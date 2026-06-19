import Foundation

public struct UsageSnapshot: Codable, Equatable {
    public let version: Int
    public let generatedAt: String
    public let today: TodayUsage
    public let accounts: UsageAccounts

    public init(version: Int, generatedAt: String, today: TodayUsage, accounts: UsageAccounts) {
        self.version = version
        self.generatedAt = generatedAt
        self.today = today
        self.accounts = accounts
    }

    public static func decode(from data: Data) throws -> UsageSnapshot {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(UsageSnapshot.self, from: data)
    }
}

public struct TodayUsage: Codable, Equatable {
    public let date: String
    public let totalTokens: Int
    public let gptCodexTokens: Int
    public let claudeCodeTokens: Int

    public init(date: String, totalTokens: Int, gptCodexTokens: Int, claudeCodeTokens: Int) {
        self.date = date
        self.totalTokens = totalTokens
        self.gptCodexTokens = gptCodexTokens
        self.claudeCodeTokens = claudeCodeTokens
    }
}

public struct UsageAccounts: Codable, Equatable {
    public let gptCodex: AccountUsage
    public let claudeCode: AccountUsage

    public init(gptCodex: AccountUsage, claudeCode: AccountUsage) {
        self.gptCodex = gptCodex
        self.claudeCode = claudeCode
    }
}

public struct AccountUsage: Codable, Equatable {
    public let label: String
    public let totalTokens: Int
    public let dailyUsage: [String: DailyUsage]
    public let hourlyUsage: [String: HourlyUsage]?
    public let quota: [String: QuotaWindow]?
    public let collector: String
    public let eventCount: Int?
    public let recordCount: Int?
    public let duplicateCount: Int?

    public init(
        label: String,
        totalTokens: Int,
        dailyUsage: [String: DailyUsage],
        hourlyUsage: [String: HourlyUsage]? = nil,
        quota: [String: QuotaWindow]?,
        collector: String,
        eventCount: Int? = nil,
        recordCount: Int? = nil,
        duplicateCount: Int? = nil
    ) {
        self.label = label
        self.totalTokens = totalTokens
        self.dailyUsage = dailyUsage
        self.hourlyUsage = hourlyUsage
        self.quota = quota
        self.collector = collector
        self.eventCount = eventCount
        self.recordCount = recordCount
        self.duplicateCount = duplicateCount
    }
}

public struct DailyUsage: Codable, Equatable {
    public let inputTokens: Int?
    public let cachedInputTokens: Int?
    public let cacheCreationInputTokens: Int?
    public let cacheReadInputTokens: Int?
    public let outputTokens: Int?
    public let totalTokens: Int
    public let eventCount: Int?
    public let recordCount: Int?

    public init(
        inputTokens: Int? = nil,
        cachedInputTokens: Int? = nil,
        cacheCreationInputTokens: Int? = nil,
        cacheReadInputTokens: Int? = nil,
        outputTokens: Int? = nil,
        totalTokens: Int,
        eventCount: Int? = nil,
        recordCount: Int? = nil
    ) {
        self.inputTokens = inputTokens
        self.cachedInputTokens = cachedInputTokens
        self.cacheCreationInputTokens = cacheCreationInputTokens
        self.cacheReadInputTokens = cacheReadInputTokens
        self.outputTokens = outputTokens
        self.totalTokens = totalTokens
        self.eventCount = eventCount
        self.recordCount = recordCount
    }
}

public struct HourlyUsage: Codable, Equatable {
    public let inputTokens: Int?
    public let cachedInputTokens: Int?
    public let cacheCreationInputTokens: Int?
    public let cacheReadInputTokens: Int?
    public let outputTokens: Int?
    public let totalTokens: Int
    public let eventCount: Int?
    public let recordCount: Int?

    public init(
        inputTokens: Int? = nil,
        cachedInputTokens: Int? = nil,
        cacheCreationInputTokens: Int? = nil,
        cacheReadInputTokens: Int? = nil,
        outputTokens: Int? = nil,
        totalTokens: Int,
        eventCount: Int? = nil,
        recordCount: Int? = nil
    ) {
        self.inputTokens = inputTokens
        self.cachedInputTokens = cachedInputTokens
        self.cacheCreationInputTokens = cacheCreationInputTokens
        self.cacheReadInputTokens = cacheReadInputTokens
        self.outputTokens = outputTokens
        self.totalTokens = totalTokens
        self.eventCount = eventCount
        self.recordCount = recordCount
    }
}

public struct QuotaWindow: Codable, Equatable {
    public let label: String?
    public let usedPercent: Double
    public let remainingPercent: Double
    public let windowMinutes: Int?
    public let resetsAt: String?
    public let resetsText: String?

    public init(
        label: String? = nil,
        usedPercent: Double,
        remainingPercent: Double,
        windowMinutes: Int? = nil,
        resetsAt: String? = nil,
        resetsText: String? = nil
    ) {
        self.label = label
        self.usedPercent = usedPercent
        self.remainingPercent = remainingPercent
        self.windowMinutes = windowMinutes
        self.resetsAt = resetsAt
        self.resetsText = resetsText
    }
}
