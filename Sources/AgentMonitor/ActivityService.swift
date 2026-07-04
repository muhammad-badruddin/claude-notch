import Foundation

@MainActor
final class ActivityService: ObservableObject {
    @Published var activeSessionCount: Int = 0
    @Published var tokensToday: Int = 0

    var compactLabel: String {
        activeSessionCount > 0 ? "\(activeSessionCount) active" : "idle"
    }

    private var timer: Timer?
    private let projectsDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/projects")

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    private func refresh() {
        let fm = FileManager.default
        guard let projectDirs = try? fm.contentsOfDirectory(at: projectsDir, includingPropertiesForKeys: nil) else {
            activeSessionCount = 0
            tokensToday = 0
            return
        }

        let now = Date()
        let calendar = Calendar.current
        var active = 0
        var tokens = 0

        for projectDir in projectDirs {
            guard let files = try? fm.contentsOfDirectory(at: projectDir, includingPropertiesForKeys: nil) else { continue }
            for file in files where file.pathExtension == "jsonl" {
                guard let attrs = try? fm.attributesOfItem(atPath: file.path),
                      let mtime = attrs[.modificationDate] as? Date else { continue }

                if now.timeIntervalSince(mtime) < 60 {
                    active += 1
                }
                if calendar.isDateInToday(mtime) {
                    tokens += Self.sumTokens(in: file, calendar: calendar)
                }
            }
        }

        activeSessionCount = active
        tokensToday = tokens
    }

    // ponytail: naive full-file rescan every tick, switch to incremental tail-read if it gets slow
    private static func sumTokens(in file: URL, calendar: Calendar) -> Int {
        guard let content = try? String(contentsOf: file, encoding: .utf8) else { return 0 }
        let today = Date()
        var total = 0
        for line in content.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let timestampString = obj["timestamp"] as? String,
                  let timestamp = ISO8601DateFormatter().date(from: timestampString),
                  calendar.isDate(timestamp, inSameDayAs: today),
                  let message = obj["message"] as? [String: Any],
                  let usage = message["usage"] as? [String: Any] else { continue }

            total += (usage["input_tokens"] as? Int ?? 0)
            total += (usage["output_tokens"] as? Int ?? 0)
            total += (usage["cache_creation_input_tokens"] as? Int ?? 0)
        }
        return total
    }
}
