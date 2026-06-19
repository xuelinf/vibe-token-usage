import Foundation
import VibeRadarCore

struct UsageCollectorRunner: Sendable {
    func loadSnapshot() async throws -> UsageSnapshot {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let data = try runCollector()
                    let snapshot = try UsageSnapshot.decode(from: data)
                    continuation.resume(returning: snapshot)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

private func runCollector() throws -> Data {
    let scriptURL = try collectorScriptURL()
    let nodeURL = try nodeExecutableURL()
    let process = Process()
    let output = Pipe()
    let errorOutput = Pipe()

    process.executableURL = nodeURL
    process.arguments = [scriptURL.path, "--pretty"]
    process.standardOutput = output
    process.standardError = errorOutput
    process.environment = collectorEnvironment()

    try process.run()
    process.waitUntilExit()

    let data = output.fileHandleForReading.readDataToEndOfFile()
    let errorData = errorOutput.fileHandleForReading.readDataToEndOfFile()

    guard process.terminationStatus == 0 else {
        let message = String(data: errorData, encoding: .utf8) ?? "collector failed"
        throw CollectorRunnerError.collectorFailed(message.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    return data
}

private func collectorScriptURL() throws -> URL {
    let fileManager = FileManager.default

    if let bundled = Bundle.main.resourceURL?.appendingPathComponent("scripts/vibe-radar-collector.mjs"),
       fileManager.fileExists(atPath: bundled.path) {
        return bundled
    }

    let cwd = URL(fileURLWithPath: fileManager.currentDirectoryPath)
    let candidates = [
        cwd.appendingPathComponent("../vibe-radar-prototype/scripts/vibe-radar-collector.mjs").standardized,
        cwd.appendingPathComponent("works/vibe-radar-prototype/scripts/vibe-radar-collector.mjs").standardized
    ]

    for candidate in candidates where fileManager.fileExists(atPath: candidate.path) {
        return candidate
    }

    throw CollectorRunnerError.missingCollectorScript
}

private func nodeExecutableURL() throws -> URL {
    let fileManager = FileManager.default
    let localBinNode = URL(fileURLWithPath: NSHomeDirectory())
        .appendingPathComponent(".local/bin/node")
    let pathCandidates = (ProcessInfo.processInfo.environment["PATH"] ?? "")
        .split(separator: ":")
        .map { URL(fileURLWithPath: String($0)).appendingPathComponent("node") }

    let candidates = [localBinNode] + pathCandidates + [
        URL(fileURLWithPath: "/opt/homebrew/bin/node"),
        URL(fileURLWithPath: "/usr/local/bin/node"),
        URL(fileURLWithPath: "/usr/bin/node")
    ]

    for candidate in candidates where fileManager.isExecutableFile(atPath: candidate.path) {
        return candidate
    }

    throw CollectorRunnerError.missingNode
}

private func collectorEnvironment() -> [String: String] {
    var environment = ProcessInfo.processInfo.environment
    let defaultPath = "\(NSHomeDirectory())/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    let existingPath = environment["PATH"] ?? ""
    environment["PATH"] = existingPath.isEmpty ? defaultPath : "\(defaultPath):\(existingPath)"
    return environment
}

enum CollectorRunnerError: LocalizedError {
    case missingCollectorScript
    case missingNode
    case collectorFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingCollectorScript:
            return "找不到 AI航行日记 collector 脚本"
        case .missingNode:
            return "找不到 Node.js，无法运行 collector"
        case .collectorFailed(let message):
            return message.isEmpty ? "collector 运行失败" : message
        }
    }
}
