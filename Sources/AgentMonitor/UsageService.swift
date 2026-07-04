import Foundation
import Security

@MainActor
final class UsageService: ObservableObject {
    @Published var fiveHourPercentLeft: Int = 100
    @Published var fiveHourFractionUsed: Double = 0
    @Published var fiveHourResetLabel: String = "—"
    @Published var weeklyPercentLeft: Int = 100
    @Published var weeklyFractionUsed: Double = 0
    @Published var weeklyResetLabel: String = "—"
    @Published var isStale: Bool = false

    var compactLabel: String { "\(fiveHourPercentLeft)% left" }

    private var timer: Timer?
    private let pollInterval: TimeInterval = 180

    func start() {
        Task { await poll() }
        timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.poll() }
        }
    }

    private func poll() async {
        guard let token = Self.readAccessToken() else {
            isStale = true
            return
        }
        do {
            let usage = try await Self.fetchUsage(token: token)
            apply(usage)
            isStale = false
        } catch {
            isStale = true
        }
    }

    private func apply(_ usage: UsageResponse) {
        fiveHourFractionUsed = usage.fiveHour.utilization
        fiveHourPercentLeft = Int(((1 - usage.fiveHour.utilization) * 100).rounded())
        fiveHourResetLabel = "resets \(Self.formatTime(usage.fiveHour.resetsAt))"

        weeklyFractionUsed = usage.sevenDay.utilization
        weeklyPercentLeft = Int(((1 - usage.sevenDay.utilization) * 100).rounded())
        weeklyResetLabel = "resets \(Self.formatDate(usage.sevenDay.resetsAt))"
    }

    private static func formatTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: date)
    }

    private static func formatDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: date)
    }

    /// Reads the Claude Code OAuth token the CLI stores under this keychain service name.
    /// Triggers a one-time "AgentMonitor wants to access..." prompt on first read.
    private static func readAccessToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "Claude Code-credentials",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let oauth = json["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String else {
            return nil
        }
        return token
    }

    /// Undocumented endpoint (used internally by `claude /usage`); the User-Agent header
    /// is required or the server 429s every request regardless of rate.
    private static func fetchUsage(token: String) async throws -> UsageResponse {
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("claude-code/1.0.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try UsageResponse.parse(data: data)
    }
}

struct UsageWindow {
    let utilization: Double
    let resetsAt: Date
}

struct UsageResponse {
    let fiveHour: UsageWindow
    let sevenDay: UsageWindow

    static func parse(data: Data) throws -> UsageResponse {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }
        return UsageResponse(
            fiveHour: try window(json, "five_hour"),
            sevenDay: try window(json, "seven_day")
        )
    }

    // Confirmed against a live response: "utilization" is 0-100 percent used, and
    // "resets_at" carries fractional seconds (e.g. "...:09.609178+00:00").
    private static let resetsAtFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static func window(_ json: [String: Any], _ key: String) throws -> UsageWindow {
        guard let w = json[key] as? [String: Any],
              let percentUsed = w["utilization"] as? Double,
              let resetsAtString = w["resets_at"] as? String,
              let resetsAt = resetsAtFormatter.date(from: resetsAtString) else {
            throw URLError(.cannotParseResponse)
        }
        return UsageWindow(utilization: percentUsed / 100, resetsAt: resetsAt)
    }
}
