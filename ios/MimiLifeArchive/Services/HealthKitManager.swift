import Foundation
import HealthKit

@MainActor
final class HealthKitManager: ObservableObject {
    static let shared = HealthKitManager()
    private let store = HKHealthStore()
    @Published var isAuthorized = false
    @Published var statusMessage = "未授权"

    func requestAuthorization() {
        guard HKHealthStore.isHealthDataAvailable() else {
            statusMessage = "当前设备不支持 HealthKit"
            return
        }
        guard let weightType = HKObjectType.quantityType(forIdentifier: .bodyMass),
              let stepType = HKObjectType.quantityType(forIdentifier: .stepCount),
              let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return
        }
        let readTypes: Set<HKObjectType> = [weightType, stepType, sleepType]
        store.requestAuthorization(toShare: nil, read: readTypes) { success, err in
            Task { @MainActor in
                self.isAuthorized = success
                self.statusMessage = success ? "已连接 Apple 健康" : (err?.localizedDescription ?? "授权被拒绝")
            }
        }
    }

    func importLatestWeight(into db: DatabaseManager) {
        guard isAuthorized, let weightType = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        let query = HKSampleQuery(sampleType: weightType, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
            guard let sample = samples?.first as? HKQuantitySample else { return }
            let kg = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
            Task { @MainActor in
                db.addHealthMetric(type: "weight", value: kg, unit: "kg", source: "healthkit", notes: "Apple 健康导入")
            }
        }
        store.execute(query)
    }
}
