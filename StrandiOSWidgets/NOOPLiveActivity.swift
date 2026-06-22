import WidgetKit
import SwiftUI
import ActivityKit
import StrandDesign

/// Live Activity for an active live-HR session — shown on the Lock Screen and in the Dynamic Island.
struct NOOPLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NOOPActivityAttributes.self) { context in
            // Lock Screen / banner presentation.
            HStack(spacing: 14) {
                Image(systemName: "waveform.path.ecg")
                    .font(.title2)
                    .foregroundStyle(StrandPalette.statusCritical)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.title)
                        .font(.caption).foregroundStyle(StrandPalette.textSecondary)
                    Text("\(context.state.bpm.map(String.init) ?? "–") bpm")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(StrandPalette.textPrimary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    if let r = context.state.recovery {
                        liveStat("Charge", value: "\(r)%", tint: StrandPalette.recoveryColor(Double(r)))
                    }
                    if let effort = context.state.effort {
                        liveStat("Effort", value: "\(effort)", tint: StrandPalette.effortTint(fraction: Double(effort) / 100.0))
                    }
                }
            }
            .padding()
            .activityBackgroundTint(StrandPalette.surfaceBase)
            .activitySystemActionForegroundColor(StrandPalette.textPrimary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(context.state.bpm.map(String.init) ?? "–")", systemImage: "heart.fill")
                        .foregroundStyle(StrandPalette.statusCritical)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        if let r = context.state.recovery {
                            Text("\(r)%")
                                .font(.headline)
                        }
                        if let effort = context.state.effort {
                            Text("E \(effort)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(StrandPalette.effortColor)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 10) {
                        Text(context.attributes.title)
                        if let r = context.state.recovery {
                            Label("\(r)%", systemImage: "heart.fill")
                                .foregroundStyle(StrandPalette.recoveryColor(Double(r)))
                        }
                        if let effort = context.state.effort {
                            Label("\(effort)", systemImage: "figure.run")
                                .foregroundStyle(StrandPalette.effortColor)
                        }
                    }
                    .font(.caption)
                }
            } compactLeading: {
                Image(systemName: "heart.fill").foregroundStyle(StrandPalette.statusCritical)
            } compactTrailing: {
                Text("\(context.state.bpm.map(String.init) ?? "–")")
            } minimal: {
                Image(systemName: "heart.fill").foregroundStyle(StrandPalette.statusCritical)
            }
        }
    }

    private func liveStat(_ label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(StrandPalette.textSecondary)
            Text(value)
                .font(.headline)
                .foregroundStyle(tint)
        }
    }
}
