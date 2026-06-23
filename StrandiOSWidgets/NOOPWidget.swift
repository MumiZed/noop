import WidgetKit
import SwiftUI
import StrandDesign

/// Timeline entry backed by the latest `WidgetSnapshot` the app published into the App Group.
struct NOOPEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct NOOPProvider: TimelineProvider {
    func placeholder(in context: Context) -> NOOPEntry {
        NOOPEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (NOOPEntry) -> Void) {
        completion(NOOPEntry(date: Date(), snapshot: WidgetSnapshot.load() ?? .placeholder))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NOOPEntry>) -> Void) {
        let snap = WidgetSnapshot.load() ?? .placeholder
        // Refresh roughly every 15 minutes; the app also forces a reload when it publishes fresh data.
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [NOOPEntry(date: Date(), snapshot: snap)], policy: .after(next)))
    }
}

/// The glanceable widget - the iOS analogue of the macOS menu-bar extra.
struct NOOPWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NOOPEntry

    private var snap: WidgetSnapshot { entry.snapshot }

    var body: some View {
        switch family {
        case .accessoryCircular:
            recoveryGauge
        case .accessoryInline:
            Text(inlineText)
        case .accessoryRectangular:
            rectangular
        case .systemMedium:
            mediumHome
        case .systemLarge:
            largeHome
        default:
            smallHome
        }
    }

    private var recoveryColor: Color {
        snap.recovery.map { StrandPalette.recoveryColor(Double($0)) } ?? StrandPalette.textTertiary
    }

    private var effortColor: Color {
        snap.effort.map { StrandPalette.effortTint(fraction: Double($0) / 100.0) } ?? StrandPalette.textTertiary
    }

    private var restColor: Color {
        snap.rest.map { StrandPalette.recoveryColor(Double($0)) } ?? StrandPalette.textTertiary
    }

    private var batteryColor: Color {
        guard let pct = snap.batteryPct else { return StrandPalette.textTertiary }
        return pct <= 15 ? StrandPalette.statusCritical : StrandPalette.textSecondary
    }

    private var inlineText: String {
        var parts: [String] = []
        if let r = snap.recovery { parts.append("Charge \(r)%") }
        if let e = snap.effort { parts.append("Effort \(e)") }
        if let rest = snap.rest { parts.append("Rest \(rest)%") }
        if let b = snap.bpm { parts.append("\(b) bpm") }
        return parts.isEmpty ? "NOOP" : parts.joined(separator: " | ")
    }

    private var recoveryGauge: some View {
        Gauge(value: Double(snap.recovery ?? 0), in: 0...100) {
            Text("Charge")
        } currentValueLabel: {
            Text(snap.recovery.map { "\($0)" } ?? "-")
        }
        .gaugeStyle(.accessoryCircular)
        .tint(recoveryColor)
        .accessibilityLabel("Charge")
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                compactScore("Charge", value: percent(snap.recovery), color: recoveryColor)
                compactScore("Effort", value: plain(snap.effort), color: effortColor)
                compactScore("Rest", value: percent(snap.rest), color: restColor)
            }
            Text("\(plain(snap.bpm)) bpm | \(plain(snap.hrv)) ms HRV | \(percent(snap.batteryPct))")
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(snap.bonded ? "Strap connected" : "Strap offline")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var smallHome: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("NOOP")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(StrandPalette.textSecondary)
                Spacer()
                Circle()
                    .fill(snap.bonded ? StrandPalette.statusPositive : StrandPalette.statusCritical)
                    .frame(width: 8, height: 8)
            }
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(snap.recovery.map(String.init) ?? "-")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(recoveryColor)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("%").font(.headline).foregroundStyle(StrandPalette.textTertiary)
            }
            Text("Charge").font(.caption).foregroundStyle(StrandPalette.textTertiary)
            Spacer(minLength: 0)
            HStack {
                Label(plain(snap.bpm), systemImage: "waveform.path.ecg")
                Spacer()
                Label(percent(snap.batteryPct), systemImage: "battery.50")
            }
            .font(.caption2)
            .foregroundStyle(StrandPalette.textSecondary)
        }
        .padding(12)
    }

    private var mediumHome: some View {
        HStack(alignment: .center, spacing: 14) {
            chargeHero
                .frame(width: 96)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    scoreTile(label: "Effort", value: plain(snap.effort), color: effortColor, systemImage: "flame.fill")
                    scoreTile(label: "Rest", value: percent(snap.rest), color: restColor, systemImage: "moon.stars.fill")
                }
                footerStats
            }
        }
        .padding(12)
    }

    private var largeHome: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("NOOP")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(StrandPalette.textSecondary)
                Spacer()
                connectionBadge
            }
            HStack(alignment: .center, spacing: 12) {
                chargeHero
                scoreTile(label: "Effort", value: plain(snap.effort), color: effortColor, systemImage: "flame.fill")
                scoreTile(label: "Rest", value: percent(snap.rest), color: restColor, systemImage: "moon.stars.fill")
            }
            footerStats
        }
        .padding(14)
    }

    private var chargeHero: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: "heart.circle.fill")
                    .foregroundStyle(recoveryColor)
                Text("Charge")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(StrandPalette.textSecondary)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(snap.recovery.map(String.init) ?? "-")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(recoveryColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                Text("%")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(StrandPalette.textTertiary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Charge \(percent(snap.recovery))")
    }

    private var footerStats: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                miniStat("HR", value: "\(plain(snap.bpm)) bpm", systemImage: "waveform.path.ecg", color: StrandPalette.metricRose)
                miniStat("HRV", value: "\(plain(snap.hrv)) ms", systemImage: "waveform", color: StrandPalette.metricPurple)
                miniStat("RHR", value: "\(plain(snap.restingHr)) bpm", systemImage: "heart", color: StrandPalette.metricRose)
                miniStat("Battery", value: percent(snap.batteryPct), systemImage: "battery.50", color: batteryColor)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    miniStat("HR", value: "\(plain(snap.bpm)) bpm", systemImage: "waveform.path.ecg", color: StrandPalette.metricRose)
                    miniStat("HRV", value: "\(plain(snap.hrv)) ms", systemImage: "waveform", color: StrandPalette.metricPurple)
                }
                HStack(spacing: 8) {
                    miniStat("RHR", value: "\(plain(snap.restingHr)) bpm", systemImage: "heart", color: StrandPalette.metricRose)
                    miniStat("Battery", value: percent(snap.batteryPct), systemImage: "battery.50", color: batteryColor)
                }
            }
        }
        .font(.caption2)
    }

    private var connectionBadge: some View {
        Label(snap.bonded ? "Connected" : "Offline",
              systemImage: snap.bonded ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(snap.bonded ? StrandPalette.statusPositive : StrandPalette.statusCritical)
            .lineLimit(1)
    }

    private func scoreTile(label: String, value: String, color: Color, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .foregroundStyle(color)
                Text(label)
                    .foregroundStyle(StrandPalette.textSecondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(StrandPalette.surfaceRaised.opacity(0.74), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func miniStat(_ label: String, value: String, systemImage: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .foregroundStyle(color)
            Text(label)
                .foregroundStyle(StrandPalette.textTertiary)
            Text(value)
                .foregroundStyle(StrandPalette.textSecondary)
                .monospacedDigit()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    private func compactScore(_ label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func percent(_ value: Int?) -> String {
        value.map { "\($0)%" } ?? "-"
    }

    private func plain(_ value: Int?) -> String {
        value.map(String.init) ?? "-"
    }
}

struct NOOPWidget: Widget {
    let kind = "NOOPWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NOOPProvider()) { entry in
            if #available(iOS 17.0, *) {
                NOOPWidgetView(entry: entry)
                    .containerBackground(StrandPalette.surfaceBase, for: .widget)
            } else {
                NOOPWidgetView(entry: entry)
                    .padding()
                    .background(StrandPalette.surfaceBase)
            }
        }
        .configurationDisplayName("NOOP Charge")
        .description("Charge, Effort, Rest, heart rate, and strap battery at a glance.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryInline, .accessoryRectangular
        ])
    }
}
