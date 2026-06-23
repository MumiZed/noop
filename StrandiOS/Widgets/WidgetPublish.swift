#if os(iOS)
import Foundation
import WidgetKit
import StrandAnalytics

extension WidgetSnapshot {
    /// Build a glance snapshot from the live app state and publish it to the shared App Group, then
    /// ask WidgetKit to refresh. Called when the app becomes active and after a Health sync.
    @MainActor
    static func publish(from model: AppModel) {
        let displayDay = model.repo.today ?? model.repo.days.last
        // Charge carries forward like Today, so the widget does not blank after the logical day rolls.
        let recovery = model.repo.days.last(where: { $0.recovery != nil })?.recovery
        let effort = displayDay?.strain ?? model.repo.days.last(where: { $0.strain != nil })?.strain
        let rest = model.repo.days.reversed().compactMap { AnalyticsEngine.Rest.composite(daily: $0) }.first
        let hrv = displayDay?.avgHrv ?? model.repo.days.last(where: { $0.avgHrv != nil })?.avgHrv
        let restingHr = displayDay?.restingHr ?? model.repo.days.last(where: { $0.restingHr != nil })?.restingHr
        let steps = displayDay?.steps ?? model.repo.days.last(where: { $0.steps != nil })?.steps
        let snap = WidgetSnapshot(
            recovery: recovery.map { Int($0.rounded()) },
            effort: effort.map { Int($0.rounded()) },
            rest: rest.map { Int($0.rounded()) },
            bpm: model.bpm ?? model.live.heartRate,
            hrv: hrv.map { Int($0.rounded()) },
            restingHr: restingHr,
            steps: steps,
            batteryPct: model.live.batteryPct.map { Int($0.rounded()) },
            bonded: model.live.bonded,
            updated: Date()
        )
        snap.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
#endif
