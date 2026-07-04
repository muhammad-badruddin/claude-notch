import SwiftUI
import AppKit

struct NotchRootView: View {
    let isExpanded: Bool
    let notchWidth: CGFloat
    let compactHeight: CGFloat
    @ObservedObject var usage: UsageService
    @ObservedObject var activity: ActivityService

    var body: some View {
        ZStack(alignment: .top) {
            Color.black
            if isExpanded {
                ExpandedView(topInset: compactHeight, usage: usage, activity: activity)
            } else {
                CompactView(notchWidth: notchWidth, usage: usage, activity: activity)
            }
        }
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: isExpanded ? 20 : 10,
                bottomTrailingRadius: isExpanded ? 20 : 10,
                topTrailingRadius: 0,
                style: .continuous
            )
        )
    }
}

private struct CompactView: View {
    let notchWidth: CGFloat
    @ObservedObject var usage: UsageService
    @ObservedObject var activity: ActivityService

    var body: some View {
        HStack(spacing: 0) {
            Text(usage.compactLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white)
                .padding(.leading, 14)

            Spacer(minLength: 8)
            Spacer().frame(width: notchWidth)
            Spacer(minLength: 8)

            HStack(spacing: 4) {
                Circle()
                    .fill(activity.activeSessionCount > 0 ? Color.green : Color.gray)
                    .frame(width: 6, height: 6)
                Text(activity.compactLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white)
            }
            .padding(.trailing, 14)
        }
        .frame(maxHeight: .infinity)
    }
}

private struct ExpandedView: View {
    let topInset: CGFloat
    @ObservedObject var usage: UsageService
    @ObservedObject var activity: ActivityService

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Spacer().frame(height: topInset + 6)

            usageRow(title: "5h session", percentLeft: usage.fiveHourPercentLeft,
                     fractionUsed: usage.fiveHourFractionUsed, resetLabel: usage.fiveHourResetLabel)

            usageRow(title: "Weekly", percentLeft: usage.weeklyPercentLeft,
                     fractionUsed: usage.weeklyFractionUsed, resetLabel: usage.weeklyResetLabel)

            Divider().background(Color.white.opacity(0.2))

            HStack {
                Circle()
                    .fill(activity.activeSessionCount > 0 ? Color.green : Color.gray)
                    .frame(width: 8, height: 8)
                Text(activity.activeSessionCount > 0 ? "\(activity.activeSessionCount) active session(s)" : "No active sessions")
                Spacer()
                Text("\(activity.tokensToday) tokens today")
                    .foregroundColor(.white.opacity(0.6))
            }
            .font(.system(size: 12))

            if usage.isStale {
                Text("Usage data stale — retrying…")
                    .font(.system(size: 10))
                    .foregroundColor(.orange)
            }

            Spacer()

            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.5))
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .foregroundColor(.white)
    }

    private func usageRow(title: String, percentLeft: Int, fractionUsed: Double, resetLabel: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 12, weight: .medium))
                Spacer()
                Text("\(percentLeft)% left").font(.system(size: 12))
            }
            ProgressView(value: fractionUsed)
                .tint(.white)
            Text(resetLabel)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.5))
        }
    }
}
