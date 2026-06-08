import Foundation
import HealthKit

/// Reads steps + exercise minutes from HealthKit (last 7 days) so Insights can relate movement
/// to focus. Health data stays ON DEVICE — it is never sent to the backend.
@MainActor
@Observable
final class HealthService {
    static let shared = HealthService()

    struct DaySteps: Identifiable {
        let id = UUID()
        let date: Date
        let label: String
        let steps: Int
    }

    private let store = HKHealthStore()
    /// DEBUG/QA: serve canned data instead of touching HealthKit.
    var demoMode = false

    private(set) var authorized = false
    private(set) var weeklySteps: [DaySteps] = []
    private(set) var exerciseMinutes = 0

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    var totalSteps: Int { weeklySteps.reduce(0) { $0 + $1.steps } }
    /// Days with a meaningful amount of movement.
    var activeDays: Int { weeklySteps.filter { $0.steps >= 2000 }.count }
    var hasData: Bool { totalSteps > 0 || exerciseMinutes > 0 }

    @discardableResult
    func requestAuthorization() async -> Bool {
        if demoMode { authorized = true; return true }
        guard isAvailable else { return false }
        let read: Set<HKObjectType> = [
            HKQuantityType(.stepCount),
            HKQuantityType(.appleExerciseTime),
        ]
        do {
            try await store.requestAuthorization(toShare: [], read: read)
            authorized = true
            return true
        } catch {
            return false
        }
    }

    func loadWeek() async {
        if demoMode { loadDemo(); return }
        guard isAvailable, authorized else { return }
        await loadSteps()
        await loadExercise()
    }

    // MARK: HealthKit queries

    private var weekStart: Date {
        let cal = Calendar.current
        return cal.date(byAdding: .day, value: -6, to: cal.startOfDay(for: .now)) ?? .now
    }

    private func loadSteps() async {
        let type = HKQuantityType(.stepCount)
        let cal = Calendar.current
        let start = weekStart
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
        let symbols = DateFormatter().shortWeekdaySymbols ?? []

        let days: [DaySteps] = await withCheckedContinuation { cont in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: start,
                intervalComponents: DateComponents(day: 1)
            )
            query.initialResultsHandler = { _, collection, _ in
                var result: [DaySteps] = []
                collection?.enumerateStatistics(from: start, to: .now) { stat, _ in
                    let steps = Int(stat.sumQuantity()?.doubleValue(for: .count()) ?? 0)
                    let wd = cal.component(.weekday, from: stat.startDate) - 1
                    let label = symbols.indices.contains(wd) ? symbols[wd] : ""
                    result.append(DaySteps(date: stat.startDate, label: label, steps: steps))
                }
                cont.resume(returning: result)
            }
            store.execute(query)
        }
        weeklySteps = days
    }

    private func loadExercise() async {
        let type = HKQuantityType(.appleExerciseTime)
        let predicate = HKQuery.predicateForSamples(withStart: weekStart, end: .now)
        let minutes: Int = await withCheckedContinuation { cont in
            let query = HKStatisticsQuery(
                quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum
            ) { _, stats, _ in
                let value = stats?.sumQuantity()?.doubleValue(for: .minute()) ?? 0
                cont.resume(returning: Int(value))
            }
            store.execute(query)
        }
        exerciseMinutes = minutes
    }

    private func loadDemo() {
        let cal = Calendar.current
        let symbols = DateFormatter().shortWeekdaySymbols ?? []
        let sample = [4200, 8100, 3000, 9500, 6200, 11000, 7400]
        weeklySteps = (0..<7).map { i in
            let day = cal.date(byAdding: .day, value: i - 6, to: cal.startOfDay(for: .now)) ?? .now
            let wd = cal.component(.weekday, from: day) - 1
            let label = symbols.indices.contains(wd) ? symbols[wd] : ""
            return DaySteps(date: day, label: label, steps: sample[i])
        }
        exerciseMinutes = 142
        authorized = true
    }
}
