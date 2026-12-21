import Foundation


public struct RateLimitWindow: Codable, Equatable, Sendable {
    public let usedPercent: Double
    public let windowDurationMins: Int
    public let resetsAt: TimeInterval

    public init(usedPercent: Double, windowDurationMins: Int, resetsAt: TimeInterval) {
        self.usedPercent = usedPercent
        self.windowDurationMins = windowDurationMins
        self.resetsAt = resetsAt
    }
}

public enum WeeklyUsageNormalizer {
    public static let fiveHourMinutes = 5 * 60
    public static let minimumWeeklyMinutes = 6 * 24 * 60
    public static let maximumWeeklyMinutes = 8 * 24 * 60

    public static func normalize(
        _ windows: [RateLimitWindow], resetCreditsRemaining: Int? = nil,
        resetCredits: [BankedResetCredit]? = nil,
        planType: String? = nil,
        now: Date? = nil
    ) throws -> WeeklyUsage {
        guard let weekly = windows
            .filter({ minimumWeeklyMinutes...maximumWeeklyMinutes ~= $0.windowDurationMins })
            .max(by: { $0.windowDurationMins < $1.windowDurationMins })
        else {
            throw CodexClientError.weeklyUsageUnavailable
        }

        let fiveHour = windows.first { $0.windowDurationMins == fiveHourMinutes }

        return WeeklyUsage(
            remainingPercent: remainingPercent(for: weekly, now: now),
            resetsAt: Date(timeIntervalSince1970: weekly.resetsAt),
            fiveHourRemainingPercent: fiveHour.map { remainingPercent(for: $0, now: now) },
            fiveHourResetsAt: fiveHour.map { Date(timeIntervalSince1970: $0.resetsAt) },
            resetCreditsRemaining: resetCreditsRemaining,
            resetCredits: resetCredits,
            planType: planType
        )
    }

    private static func remainingPercent(for window: RateLimitWindow, now: Date?) -> Int {
        if let now, now.timeIntervalSince1970 >= window.resetsAt {
            return 100
        }
        return Int(min(100, max(0, (100 - window.usedPercent).rounded())))
    }
}
