import Foundation
import VibeRadarCore

@MainActor
final class UsageViewModel: ObservableObject {
    @Published private(set) var snapshot: UsageSnapshot?
    @Published private(set) var isLoading = false
    @Published private(set) var statusText = "准备读取"

    private let runner = UsageCollectorRunner()
    private var refreshTask: Task<Void, Never>?

    deinit {
        refreshTask?.cancel()
    }

    func startAutoRefresh() {
        guard refreshTask == nil else { return }
        refresh()

        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(VibeRadarLayout.autoRefreshSeconds) * 1_000_000_000)
                guard !Task.isCancelled else { break }
                self?.refresh()
            }
        }
    }

    func refresh() {
        guard !isLoading else { return }
        isLoading = true
        statusText = "正在读取本机用量"

        Task {
            do {
                snapshot = try await runner.loadSnapshot()
                statusText = "更新于 \(Self.shortTime.string(from: Date()))"
            } catch {
                statusText = error.localizedDescription
            }
            isLoading = false
        }
    }

    private static let shortTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}
