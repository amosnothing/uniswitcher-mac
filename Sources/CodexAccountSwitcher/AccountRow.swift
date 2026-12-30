import SwiftUI
import SwitcherCore

struct CodexPlanBadge: View {
    let subscription: LiveSubscriptionState
    let usage: UsageViewState

    var body: some View {
        if let label = SubscriptionPresentation.planLabel(subscription: subscription, usage: usage) {
            Text(verbatim: label)
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.07), in: Capsule())
                .fixedSize()
        }
    }
}

struct AccountRow: View {
    private static let isoDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    let account: AccountProfile
    let usageState: UsageViewState
    let subscription: SubscriptionSnapshot?
    let subscriptionState: LiveSubscriptionState
    let isActive: Bool
    let language: AppLanguage
    let showsFiveHourUsage: Bool
    var now: Date = Date()
    @ViewState private var isHovering = false

    var body: some View {
        let title = account.inlineTitle
        let presentation = SubscriptionPresentation(state: subscriptionState, historical: subscription)
        let subscriptionDetail = presentation.detailText(
            at: now,
            language: language,
            formatDay: subscriptionDate,
            formatTimestamp: subscriptionTime
        )
        let pending = !account.isManualConfiguration && presentation.needsUpdate(at: now)
        HStack(alignment: .top, spacing: 10) {
            AccountAvatar(initials: account.initials, selected: isActive)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(verbatim: title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .help(title)
                    if !account.isManualConfiguration {
                        CodexPlanBadge(subscription: subscriptionState, usage: usageState)
                    }
                    Spacer(minLength: 0)
                    if pending {
                        StatusBadge(title: text("subscription_live_needs_update"), color: SwitcherDesign.warning)
                            .help(
                                [subscriptionDetail, usageState.refreshError].compactMap { $0 }.joined(separator: "\n"))
                    } else if let message = usageState.refreshError {
                        warningIcon(message)
                    }
                    if isActive {
                        StatusBadge(title: text("active"))
                    } else if isHovering {
                        Image(systemName: "arrow.right").foregroundStyle(.secondary)
                            .help(text("switch"))
                    }
                }
                .frame(height: 18)

                if let baseURL = account.apiBaseURL {
                    Text(verbatim: baseURL).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle).help(baseURL)
                    Text(text("manual_usage_unavailable")).foregroundStyle(Color.primary.opacity(0.49))
                } else {
                    usageContent
                    HStack(spacing: 8) {
                        Text(presentation.statusText(language: language, formatDay: subscriptionDate))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .help(subscriptionDetail)
                            .accessibilityHint(subscriptionDetail)
                        if let count = Self.visibleCredits(usageState.displayedUsage?.resetCreditsRemaining) {
                            Text("\(text("reset_credits")): \(count)").fixedSize()
                        }
                    }
                    .foregroundStyle(Color.primary.opacity(0.49))
                }
            }
            .font(.system(size: 10.5).monospacedDigit())
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .modifier(SurfaceCard(selected: isActive, hovering: isHovering))
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    static func visibleCredits(_ count: Int?) -> Int? {
        guard let count, count > 0 else { return nil }
        return count
    }

    @ViewBuilder
    private var usageContent: some View {
        switch usageState {
        case .idle:
            Text("\(text("usage")) -")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
        case .unavailable(let message):
            Text(text("usage_unavailable"))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .help(message)
        case .loaded(let usage), .stale(let usage, _):
            quotaRows(usage)
        }
    }

    private func quotaRows(_ usage: WeeklyUsage) -> some View {
        Grid(horizontalSpacing: 7, verticalSpacing: 3) {
            if showsFiveHourUsage, let remaining = usage.fiveHourRemainingPercent,
                let resetsAt = usage.fiveHourResetsAt
            {
                limitRow(
                    title: text("five_hour"),
                    remainingPercent: remaining,
                    resetsAt: resetsAt
                )
            }
            limitRow(
                title: text("weekly"),
                remainingPercent: usage.remainingPercent,
                resetsAt: usage.resetsAt
            )
        }
    }

    private func limitRow(
        title: String,
        remainingPercent: Int,
        resetsAt: Date
    ) -> some View {
        GridRow {
            Text(title)
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 38, alignment: .leading)
                .fixedSize(horizontal: true, vertical: false)

            UsageBar(remainingPercent: remainingPercent)
                .accessibilityLabel(title)
                .accessibilityValue("\(remainingPercent)\(text("left"))")

            Text("\(remainingPercent)%")
                .font(.system(size: 10.5).monospacedDigit())
                .foregroundStyle(remainingPercent == 0 ? Color.secondary : Color.primary)
                .frame(width: 31, alignment: .trailing)

            Text(resetText(for: resetsAt))
                .font(.system(size: 9.5).monospacedDigit())
                .foregroundStyle(Color.primary.opacity(0.49))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .gridColumnAlignment(.trailing)
        }
    }

    private func warningIcon(_ message: String) -> some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .font(.system(size: 9))
            .foregroundStyle(SwitcherDesign.warning)
            .help(message)
            .accessibilityLabel(message)
    }

    private func text(_ key: String) -> String {
        L10n.string(key, language: language)
    }

    private var dateLocale: Locale {
        switch language {
        case .simplifiedChinese:
            Locale(identifier: "zh_CN")
        case .english:
            Locale(identifier: "en_US")
        case .italian:
            Locale(identifier: "it_IT")
        case .system:
            switch L10n.systemLanguage(
                for: Locale.preferredLanguages.first ?? Locale.autoupdatingCurrent.identifier)
            {
            case .simplifiedChinese: Locale(identifier: "zh_CN")
            case .italian: Locale(identifier: "it_IT")
            case .english, .system: .autoupdatingCurrent
            }
        }
    }

    private func subscriptionDate(_ date: Date) -> String {
        Self.isoDayFormatter.string(from: date)
    }

    private func subscriptionTime(_ date: Date) -> String {
        date.formatted(.dateTime.year().month().day().hour().minute().locale(dateLocale))
    }

    private func resetText(for resetsAt: Date) -> String {
        String(format: text("quota_reset_time"), Self.resetFormatter.string(from: resetsAt))
    }

    private static let resetFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MM/dd HH:mm"
        return formatter
    }()
}

private struct UsageBar: View {
    let remainingPercent: Int

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.12))
                Capsule()
                    .fill(SwitcherDesign.accent)
                    .frame(width: geometry.size.width * fraction)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 4)
    }

    private var fraction: CGFloat {
        CGFloat(min(max(remainingPercent, 0), 100)) / 100
    }
}
