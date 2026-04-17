import Foundation
import HealthKit
import Observation

struct SleepStageData {
    var inBed: TimeInterval = 0
    var asleepCore: TimeInterval = 0
    var asleepDeep: TimeInterval = 0
    var asleepREM: TimeInterval = 0
    var awake: TimeInterval = 0
    
    var totalSleep: TimeInterval {
        asleepCore + asleepDeep + asleepREM
    }
    
    var totalBedTime: TimeInterval {
        inBed + asleepCore + asleepDeep + asleepREM + awake
    }
    
    var sleepEfficiency: Double {
        guard totalBedTime > 0 else { return 0 }
        return (totalSleep / totalBedTime) * 100
    }
    
    var sleepDurationText: String {
        let hours = Int(totalSleep) / 3600
        let minutes = (Int(totalSleep) % 3600) / 60
        return "\(hours)小时\(minutes)分钟"
    }
    
    var isEmpty: Bool {
        totalSleep == 0
    }
}

@Observable
final class SleepDataManager {
    var sleepData: SleepStageData?
    var isLoading = false
    var errorMessage: String?
    var isAuthorized = false
    
    private let healthStore = HKHealthStore()
    
    var isHealthKitAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }
    
    func requestAuthorization() async {
        guard isHealthKitAvailable else {
            errorMessage = "此设备不支持 HealthKit"
            return
        }
        
        let typesToRead: Set<HKObjectType> = [
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        ]
        
        do {
            try await healthStore.requestAuthorization(toShare: [], read: typesToRead)
            isAuthorized = true
        } catch {
            errorMessage = "授权失败: \(error.localizedDescription)"
        }
    }
    
    func fetchSleepData(for date: Date) async {
        isLoading = true
        errorMessage = nil
        sleepData = nil
        
        guard isHealthKitAvailable else {
            isLoading = false
            errorMessage = "此设备不支持 HealthKit"
            return
        }
        
        let calendar = Calendar.current
        
        guard let previousEvening = calendar.date(byAdding: .day, value: -1, to: date),
              let startOfPreviousEvening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: previousEvening),
              let endOfSelectedDate = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) else {
            isLoading = false
            return
        }
        
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            isLoading = false
            return
        }
        
        let predicate = HKQuery.predicateForSamples(
            withStart: startOfPreviousEvening,
            end: endOfSelectedDate,
            options: .strictStartDate
        )
        
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        
        do {
            let samples = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKCategorySample], Error>) in
                let query = HKSampleQuery(
                    sampleType: sleepType,
                    predicate: predicate,
                    limit: HKObjectQueryNoLimit,
                    sortDescriptors: [sortDescriptor]
                ) { _, samples, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: samples as? [HKCategorySample] ?? [])
                    }
                }
                healthStore.execute(query)
            }
            
            var data = SleepStageData()
            
            for sample in samples {
                let duration = sample.endDate.timeIntervalSince(sample.startDate)
                
                switch sample.value {
                case HKCategoryValueSleepAnalysis.inBed.rawValue:
                    data.inBed += duration
                case HKCategoryValueSleepAnalysis.asleepCore.rawValue:
                    data.asleepCore += duration
                case HKCategoryValueSleepAnalysis.asleepDeep.rawValue:
                    data.asleepDeep += duration
                case HKCategoryValueSleepAnalysis.asleepREM.rawValue:
                    data.asleepREM += duration
                case HKCategoryValueSleepAnalysis.awake.rawValue:
                    data.awake += duration
                case HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
                    data.asleepCore += duration
                default:
                    break
                }
            }
            
            isLoading = false
            if data.isEmpty {
                errorMessage = "Health 中暂无数据，手动输入也可以～"
            } else {
                sleepData = data
            }
            
        } catch {
            isLoading = false
            errorMessage = "获取睡眠数据失败"
        }
    }
}
