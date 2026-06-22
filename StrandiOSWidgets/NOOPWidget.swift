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

/// The glanceable widget: Charge, Effort, Rest, live/last HR, HRV, RHR, and strap battery.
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
        default:
            home
        }
    }

    private var recoveryColor: Color {
        guard let r = snap.recovery else { return StrandPalette.textTertiary }
        return r >= 67 ? StrandPalette.statusPositive : r >= 34 ? StrandPalette.statusWarning : StrandPalette.statusCritical
    }

    private var effortColor: Color {
        guard let effort = snap.effort else { return StrandPalette.textTertiary }
        return StrandPalette.effortTint(fraction: min(1, max(0, Double(effort) / 100.0)))
    }

    private var restColor: Color {
        guard let rest = snap.rest else { return StrandPalette.textTertiary }
        return StrandPalette.recoveryColor(Double(rest))
    }

    private var inlineText: String {
        var parts: [String] = []
        if let r = snap.recovery { parts.append("Charge \(r)%") }
        if let e = snap.effort { parts.append("Effort \(e)") }
        if let s = snap.rest { parts.append("Rest \(s)%") }
        if let b = snap.bpm { parts.append("\(b) bpm") }
        return parts.isEmpty ? "NOOP" : parts.joined(separator: " / ")
    }

    private var recoveryGauge: some View {
        Gauge(value: Double(snap.recovery ?? 0), in: 0...100) {
            Image(systemName: "heart.fill")
        } currentValueLabel: {
            Text(plain(snap.recovery))
        }
        .gaugeStyle(.accessoryCircular)
        .tint(recoveryColor)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(recoveryColor)
                Text("Charge \(percent(snap.recovery))")
                    .font(.headline)
                    .lineLimit(1)
                Text("Effort \(plain(snap.effort))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(effortColor)
                    .lineLimit(1)
            }
            Text("Rest \(percent(snap.rest)) / HR \(bpmText)")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(snap.bonded ? "Strap connected" : "Strap offline")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var home: some View {
        Group {
            switch family {
            case .systemMedium:
                homeMedium
            case .systemLarge:
                homeLarge
            default:
                homeSmall
            }
        }
        .padding(12)
    }

    private var homeSmall: some View {
        VStack(alignment: .leading, spacing: 10) {
            widgetHeader
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(plain(snap.recovery))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(recoveryColor)
                Text("%")
                    .font(.headline)
                    .foregroundStyle(StrandPalette.textTertiary)
            }
            Text("Charge")
                .font(.caption)
                .foregroundStyle(StrandPalette.textTertiary)
            Spacer(minLength: 0)
            HStack {
                Label(plain(snap.bpm), systemImage: "waveform.path.ecg")
                Spacer()
                Label(percent(snap.batteryPct), systemImage: "battery.50")
            }
            .font(.caption2)
            .foregroundStyle(StrandPalette.textSecondary)
        }
    }

    private var homeMedium: some View {
        VStack(alignment: .leading, spacing: 10) {
            widgetHeader
            HStack(spacing: 8) {
                scoreTile("Charge", value: percent(snap.recovery), icon: "heart.fill",
                          color: recoveryColor, prominence: .primary)
                scoreTile("Effort", value: plain(snap.effort), icon: "figure.run",
                          color: effortColor, prominence: .secondary)
                scoreTile("Rest", value: percent(snap.rest), icon: "moon.stars.fill",
                          color: restColor, prominence: .secondary)
            }
            footerRow
        }
    }

    private var homeLarge: some View {
        VStack(alignment: .leading, spacing: 12) {
            widgetHeader
            HStack(spacing: 10) {
                scoreTile("Charge", value: percent(snap.recovery), icon: "heart.fill",
                          color: recoveryColor, prominence: .primary)
                scoreTile("Effort", value: plain(snap.effort), icon: "figure.run",
                          color: effortColor, prominence: .primary)
                scoreTile("Rest", value: percent(snap.rest), icon: "moon.stars.fill",
                          color: restColor, prominence: .primary)
            }
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    footerStat("HR", value: bpmText, icon: "waveform.path.ecg")
                    footerStat("HRV", value: msText(snap.hrv), icon: "sparkles")
                }
                HStack(spacing: 8) {
                    footerStat("RHR", value: bpmText(snap.restingHr), icon: "heart")
                    footerStat("Battery", value: percent(snap.batteryPct), icon: "battery.50")
                }
            }
            Spacer(minLength: 0)
            Text("Updated \(updatedText)")
                .font(.caption2)
                .foregroundStyle(StrandPalette.textTertiary)
        }
    }

    private var widgetHeader: some View {
        HStack {
            Text("NOOP")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(StrandPalette.textSecondary)
            Spacer()
            Circle()
                .fill(snap.bonded ? StrandPalette.statusPositive : StrandPalette.statusCritical)
                .frame(width: 8, height: 8)
        }
    }

    private var footerRow: some View {
        HStack(spacing: 8) {
            footerStat("HR", value: bpmText, icon: "waveform.path.ecg")
            footerStat("HRV", value: msText(snap.hrv), icon: "sparkles")
            footerStat("RHR", value: bpmText(snap.restingHr), icon: "heart")
            footerStat("Bat", value: percent(snap.batteryPct), icon: "battery.50")
        }
    }

    private enum TileProminence {
        case primary
        case secondary
    }

    private func scoreTile(_ label: String, value: String, icon: String,
                           color: Color, prominence: TileProminence) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(color)
            Text(value)
                .font(.system(size: prominence == .primary ? 24 : 19,
                              weight: .bold, design: .rounded))
                .foregroundStyle(StrandPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(color.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func footerStat(_ label: String, value: String, icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(StrandPalette.textTertiary)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(StrandPalette.textTertiary)
                    .lineLimit(1)
                Text(value)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(StrandPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bpmText: String {
        snap.bpm.map { "\($0) bpm" } ?? "-"
    }

    private func bpmText(_ value: Int?) -> String {
        value.map { "\($0) bpm" } ?? "-"
    }

    private func msText(_ value: Int?) -> String {
        value.map { "\($0) ms" } ?? "-"
    }

    private func plain(_ value: Int?) -> String {
        value.map(String.init) ?? "-"
    }

    private func percent(_ value: Int?) -> String {
        value.map { "\($0)%" } ?? "-"
    }

    private var updatedText: String {
        let minutes = max(0, Int(Date().timeIntervalSince(snap.updated) / 60))
        if minutes < 1 { return "just now" }
        if minutes < 60 { return "\(minutes)m ago" }
        return "\(minutes / 60)h ago"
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
        .description("Charge, Effort, Rest, live heart rate, and strap battery at a glance.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryCircular, .accessoryInline, .accessoryRectangular
        ])
    }
}
