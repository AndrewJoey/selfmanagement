# Andrew Self Management App - 重构规格书

> 生成日期：2026-04-17  
> 基于对现有代码库的全面静态分析生成。

---

## 一、产品功能清单

### 1.1 核心定位
一款中文本地化、面向个人用户的 **All-in-One 生活管理 + 身心健康追踪** iOS App。它将传统生产力工具（任务、日程、项目）与自我反思（日记、心情、能量、睡眠）结合，并通过 AI 提供周期性洞察。

### 1.2 功能矩阵

| 模块 | 核心功能 | 外部依赖 |
|------|---------|---------|
| **任务管理 (任务)** | 增删改查任务；优先级（高/中/低）；截止日期；按状态筛选；与项目关联 | SwiftData |
| **日程管理 (日程)** | 日视图查看日程；Apple Calendar 双向同步；全天/定时事件；重复规则（日/周/月/年）；修改重复实例的例外处理；日历可见性选择 | EventKit |
| **日记追踪 (日记)** | 每日日记记录；心情分数(0-10)；能量值(0-10)；睡眠时长；标签系统；CSV/Markdown 批量导入导出 | SwiftData |
| **健康集成** | 从 Apple Health 自动拉取睡眠数据；展示睡眠阶段（Core/Deep/REM/Awake）的柱状图 | HealthKit + Swift Charts |
| **项目追踪 (项目)** | 项目管理；截止日期；状态（进行中/已完成/暂停）；统计关联任务完成率 | SwiftData |
| **AI 分析** | 基于选定时间范围（周/月）的日记数据，调用 LLM 生成中文总结与 2-4 条可执行建议；支持 OpenAI、MiniMax、Doubao、Zhipu、Custom 端点 | 网络 API |
| **数据可视化** | 能量/心情折线图；睡眠时长/阶段图；统计概览卡片 | Swift Charts |

---

## 二、现有代码分析

### 2.1 技术栈
- **UI**：SwiftUI（NavigationStack、Form、sheet、TabView）
- **本地持久化**：SwiftData（`TodoItem`、`Schedule`、`JournalEntry`、`Project`）
- **系统集成**：EventKit（日历同步）、HealthKit（睡眠数据）
- **图表**：Swift Charts
- **架构模式**：视图直接驱动（View-centric），无明确的 Repository / ViewModel 层

### 2.2 核心数据流转

```
┌─────────────────────────────────────────────────────────────────────┐
│                            用户操作层                                │
│   AddTaskView / ScheduleView / JournalView / ProjectListView        │
└─────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌─────────────────────────────────────────────────────────────────────┐
│                         SwiftUI + SwiftData                          │
│   @Query 读取 → View 展示 → @Bindable / modelContext 修改/保存        │
└─────────────────────────────────────────────────────────────────────┘
                                    │
                    ┌───────────────┼───────────────┐
                    ▼               ▼               ▼
            ┌───────────┐   ┌───────────┐   ┌───────────┐
            │  EventKit │   │ HealthKit │   │   LLM API │
            │ (Calendar)│   │ (Sleep)   │   │ (Analysis)│
            └───────────┘   └───────────┘   └───────────┘
```

- **SwiftData** 是单一事实来源（Single Source of Truth）。
- 视图直接通过 `@Query` 读取模型，通过 `modelContext.insert/delete/save` 写数据。
- `CalendarSyncService.shared`（单例）负责所有 EventKit 交互，在 `MainActor` 上运行。
- `SleepDataManager` 按视图生命周期创建，请求 HealthKit 授权并拉取睡眠样本。
- `LLMAPIService` 在 `JournalDashboardView` 中实例化，构造中文 Prompt 并调用配置的端点。

### 2.3 最严重的问题区域（Bug 高发 / 维护困难）

#### A. 巨型文件与职责混乱

| 文件 | 行数 | 问题描述 |
|------|------|---------|
| `ScheduleView.swift` | 866 | 主视图 + 5 个内嵌子视图（TaskRowCardView、ScheduleRowCardView、AllDayScheduleRowView、ScheduleDetailView、TaskDetailView）+ 自定义的重复规则匹配算法。一个文件干了 UI、路由、业务逻辑三件事。 |
| `CalendarSyncService.swift` | 621 | God Class。包揽了 EventKit 授权、CRUD、双向同步、孤立事件检测、重复规则字符串解析与序列化。全部塞在一个 `@MainActor` 单例里。 |
| `JournalImportView.swift` | 631 | 主视图 + CSV/Markdown 解析器 + `DocumentPickerView` 包装器 + `ParsedJournalEntry` 模型。导入逻辑与 UI 完全耦合。 |
| `AddJournalView.swift` | 436 | 主视图 + `SleepVisualizationView` + `SleepStageChart` + `Color(hex:)` Extension。子视图应该在独立文件中。 |
| `JournalDashboardView.swift` | 446 | Dashboard UI、AI 流程 UI、时间范围计算、平均值计算全部混在一个 View 里。 |

#### B. 重复规则解析逻辑重复
- `CalendarSyncService` 里有 `recurrenceRule(from:)` 和 `recurrenceRuleToString(_:)`。
- `ScheduleView` 里有 `matchesRecurrenceRule(date:rule:startDate:)`。
- **风险**：如果 iCalendar 格式兼容性或业务规则变化，必须改两处，极易遗漏导致日程显示和实际同步不一致。

#### C. 强制解包（Forced Unwraps）—— 崩溃雷区

| 位置 | 具体问题 |
|------|---------|
| `SleepDataManager.swift` | `HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!` — 若 HealthKit 类型不可用则直接闪退。 |
| `AddJournalView.swift` | `sleepManager.sleepData!` — 在 View body 中强制解包可选值。 |
| `CollapsibleMonthCalendar.swift` | `calendar.date(from: ...)!` — 边界日期可能返回 nil。 |
| `WeekViewPicker.swift` | `calendar.date(byAdding: ...)!` |
| `EnergyChartSection.swift` | `Double(prevPoint.energyValue!)` |
| `MoodChartSection.swift` | `Double(point.mood)`（`mood` 是 force-unwrapped computed property） |

#### D. 静默吞掉错误（Silent Failure）
- `try? modelContext.save()` 出现在 **数十处**（TaskListView、ProjectListView、JournalView、各 Edit View、CalendarSyncService 等）。
- 保存失败时用户完全不知情，数据可能丢失，且无法追踪问题。

#### E. 安全与配置隐患
- **LLM API Key 以 JSON 形式存储在 `UserDefaults`**。`UserDefaults` 未加密，属于严重安全隐患。
- 配置变更通过闭包回调和 `@Binding` 传递，容易形成传递漏斗。

#### F. 孤立日程弹窗是个 No-Op
- `ScheduleView.showOrphanedSchedules()` 方法只是设置 `showingOrphanedAlert = false`。
- 弹窗上的“查看”按钮没有真正展示孤立日程列表供用户操作，等于点了没反应。

#### G. 调试代码与代码异味
- 生产代码中残留大量 `print("[Sync] ...")`。
- `AddJournalView` 中声明了 `useManualSleep` 状态变量但从未真正使用。
- 日期格式化器在多处内联创建（`ScheduleRowCardView`、`TaskDetailView` 等），尽管项目里已有 `Utils/DateFormatters.swift`。
- 优先级颜色映射在 `AddTaskView`、`EditTaskView`、`TaskListView`、`ScheduleView`、`ProjectListView` 中重复出现。

---

## 三、推荐新架构设计

### 3.1 架构原则
1. **单一职责**：一个文件只做一件事（View / Service / Model / Parser）。
2. **防御式编程**：彻底移除 `!` 强制解包，所有可选值使用 `guard let` + 错误状态反馈。
3. **显式错误处理**：用 `Result` 或 `throw` 替代 `try?`，在 UI 层以 Alert / Toast 呈现。
4. **依赖注入**：用 `@Environment` 或初始化参数注入 Service，而非直接访问 `.shared` 单例。
5. **安全优先**：API Key 必须存入 **Keychain**。

### 3.2 目标架构（Modern SwiftUI + SwiftData）

```
┌──────────────────────────────────────────────────────────────────────┐
│                         Presentation Layer                           │
│   Views (纯 UI + 布局)  →  ViewModels (@Observable, 状态管理 + 业务编排) │
└──────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌──────────────────────────────────────────────────────────────────────┐
│                          Domain / Use Cases                          │
│   Protocol-based Repositories  +  Interactors / UseCase structs      │
│   (e.g. SyncCalendarUseCase, AnalyzeJournalUseCase, ImportUseCase)   │
└──────────────────────────────────────────────────────────────────────┘
                                    │
                                    ▼
┌──────────────────────────────────────────────────────────────────────┐
│                           Data Layer                                 │
│   SwiftDataRepository  │  EventKitRepository  │  HealthKitRepository │
│   LLM API Client       │  KeychainStorage     │  CSV/Markdown Parser │
└──────────────────────────────────────────────────────────────────────┘
```

### 3.3 关键设计决策

| 决策 | 说明 |
|------|------|
| **ViewModel 采用 `@Observable` (iOS 17+)** | 替代大量 `@State`，将筛选逻辑、表单验证、网络请求状态从 View 中抽离。 |
| **Repository 协议化** | 如 `CalendarRepositoryProtocol`、`JournalRepositoryProtocol`。便于单元测试和 Mock。 |
| **Service 去单例化** | `CalendarSyncService` 拆分为 `EventKitRepository`、`RecurrenceRuleParser`、`CalendarSyncOrchestrator`。通过 `EnvironmentKey` 注入到 View 层级。 |
| **引入 Result 类型 + AlertState** | 所有可能失败的操作返回 `Result<T, AppError>`，ViewModel 维护 `alertItem: AlertItem?` 统一弹窗。 |
| **SwiftData 操作集中化** | View 不再直接调用 `modelContext.save()`，统一走 Repository 的 `save()` / `delete()` 方法，内部 `do/catch` 并抛出用户可读错误。 |

---

## 四、核心数据模型设计（重构后）

### 4.1 保留的 SwiftData 实体

```swift
// MARK: - TodoItem
@Model
final class TodoItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var itemDescription: String
    var dueDate: Date?
    var isCompleted: Bool
    var priorityRaw: String // 存 rawValue，避免 enum 在 SwiftData 中的兼容问题
    var projectID: UUID?
    var createdAt: Date
    var updatedAt: Date
    
    init(...) { ... }
}

// MARK: - Schedule
@Model
final class Schedule {
    @Attribute(.unique) var id: UUID
    var title: String
    var startTime: Date
    var endTime: Date
    var isAllDay: Bool
    var location: String
    var notes: String
    
    // Apple Calendar Sync
    var calendarUID: String?
    var eventIdentifier: String?
    var isException: Bool
    var masterEventUID: String?
    var exceptionDate: Date?
    
    // Recurrence
    var recurrenceRule: String?        // iCal RRULE string
    var recurrenceEndDate: Date?
    
    // Alarms
    var hasAlarm: Bool
    var alarmOffset: TimeInterval?
    var urlString: String?
    var timeZoneIdentifier: String?
    var availabilityRaw: Int
    
    init(...) { ... }
}

// MARK: - JournalEntry
@Model
final class JournalEntry {
    @Attribute(.unique) var id: UUID
    var date: Date
    var moodScore: Int
    var energyValue: Int
    var sleepHours: Int
    var sleepMinutes: Int
    var content: String
    var tags: [String]
    var createdAt: Date
    var updatedAt: Date
    
    init(...) { ... }
}

// MARK: - Project
@Model
final class Project {
    @Attribute(.unique) var id: UUID
    var name: String
    var projectDescription: String
    var deadline: Date?
    var statusRaw: String
    var createdAt: Date
    var updatedAt: Date
    
    init(...) { ... }
}
```

### 4.2 新增/重构的非持久化模型与配置

```swift
// MARK: - AppError (统一错误)
enum AppError: LocalizedError {
    case saveFailed(underlying: Error)
    case calendarAccessDenied
    case healthKitAccessDenied
    case syncFailed(reason: String)
    case networkError(underlying: Error)
    case parsingError(reason: String)
    case invalidInput(field: String)
    
    var errorDescription: String? { ... }
}

// MARK: - AlertItem (统一弹窗状态)
struct AlertItem: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let dismissButton: String
}

// MARK: - LLMConfiguration (安全存储)
struct LLMConfiguration: Codable, Equatable {
    var provider: LLMProvider
    var apiEndpoint: String
    var modelName: String
    // ⚠️ apiKey 不在这里存储，运行时从 Keychain 读取
}

// MARK: - Keychain 封装
enum SecureStorage {
    static func saveAPIKey(_ key: String, for provider: LLMProvider) throws
    static func loadAPIKey(for provider: LLMProvider) -> String?
    static func deleteAPIKey(for provider: LLMProvider) throws
}
```

### 4.3 重复规则解析器（提取为独立工具）

```swift
/// 负责 iCalendar RRULE <-> EKRecurrenceRule 的双向转换
/// 以及判断某个日期是否命中重复规则
enum RecurrenceRuleParser {
    static func parse(from string: String) -> EKRecurrenceRule?
    static func stringify(_ rule: EKRecurrenceRule) -> String?
    static func matches(date: Date, ruleString: String, startDate: Date) -> Bool
}
```

---

## 五、分阶段重写路线图

### Phase 0: 基础设施与安全（1 周）
**目标**：建立现代 Swift 项目的底层支柱，不碰 UI。

- 创建 `AppError`、`AlertItem`。
- 实现 `SecureStorage`（Keychain 封装）并迁移 LLM API Key。
- 创建 `RecurrenceRuleParser`，将 `CalendarSyncService` 和 `ScheduleView` 中的重复规则逻辑迁移至此，并写单元测试。
- 建立 `DateFormatters` 使用规范，清理内联 Formatter。
- 引入 `PriorityTheme` / `ColorTheme` 统一颜色映射，消灭重复的颜色判断代码。

### Phase 1: 数据层与 Repository（1.5 周）
**目标**：把 SwiftData 和外部系统访问从 Views 中彻底剥离。

- 定义 Repository Protocols：`JournalRepository`、`TaskRepository`、`ScheduleRepository`、`ProjectRepository`、`CalendarRepository`、`HealthRepository`。 
- 实现 `SwiftDataJournalRepository`、`SwiftDataTaskRepository` 等，内部统一处理 `do/catch` 并将错误映射为 `AppError`。
- 重构 `CalendarSyncService`：拆分为 `EventKitCalendarRepository` + `CalendarSyncOrchestrator`。
- 重构 `SleepDataManager`：升级为 `HealthKitSleepRepository`，消除强制解包。
- 将 `LLMAPIService` 升级为 `LLMClient`（协议化），支持注入 URLSession 用于测试。

### Phase 2: ViewModel 层与状态管理（1.5 周）
**目标**：把 Views 中的业务逻辑下沉到 `@Observable` ViewModel。

- 为每个主 Tab 创建 ViewModel：`TaskListViewModel`、`ScheduleViewModel`、`JournalViewModel`、`ProjectListViewModel`、`JournalDashboardViewModel`。
- ViewModel 职责：维护 `@Query` 替代方案或接收 Repository 数据、处理用户动作、调用 UseCase、维护 Loading/Error 状态。
- 将 `Add/Edit` Sheet 的表单验证逻辑抽到 `FormViewModel` 中。
- 统一错误展示：所有 View 监听 ViewModel 的 `alertItem`，通过 `.alert(item:)` 呈现。

### Phase 3: 视图拆分与组件化（1.5 周）
**目标**：拆分巨型文件，让每个 Swift 文件 < 250 行。

- `ScheduleView`：提取 `TaskRowCard`、`ScheduleRowCard`、`AllDayScheduleRow`、`ScheduleDetailSheet`、`TaskDetailSheet` 到独立文件。
- `AddJournalView`：提取 `SleepVisualizationView`、`SleepStageChart`。
- `JournalImportView`：提取 `CSVParser`、`MarkdownParser`、`DocumentPickerView`、`ParsedJournalEntry`。
- `JournalDashboardView`：提取 `StatisticsSection`、`AIAnalysisSection`。
- 修复 `showOrphanedSchedules()` 使其真正展示可操作的孤立日程列表。
- 删除所有生产环境的 `print`，改为 `#if DEBUG` 包裹或完全移除。

### Phase 4: 导入导出与测试（1 周）
**目标**：加固边界功能和数据安全。

- 为 `CSVParser` / `MarkdownParser` 写完整单元测试（覆盖异常格式、空内容、中文标点）。
- 为 `RecurrenceRuleParser` 写边界测试（闰年、跨月、BYDAY 规则）。
- 为 Repository 写 Mock 测试。
- 对 `JournalImportView` 增加导入前冲突检测（按日期去重），避免重复导入。
- 优化 HealthKit 权限请求时机：不再在 `AddJournalView.task` 中自动请求，改为用户点击“从 Health 读取”时显式请求，提升隐私体验。

---

## 六、给 AI 的英文 Prompt（可直接复制使用）

### Prompt A: Phase 0 — Infrastructure & Security

```
Refactor the "Andrew Self Management App" iOS project to establish a solid foundation. 

Tasks:
1. Create a unified `AppError` enum with localized descriptions for: save failures, calendar access denied, HealthKit access denied, sync failures, network errors, and parsing errors.
2. Create an `AlertItem` struct and update ALL views that currently use `try? modelContext.save()` to use explicit `do/catch`, map errors to `AppError`, and present them via `.alert(item:)`.
3. Implement a `SecureStorage` Keychain wrapper. Migrate the LLM API key out of UserDefaults/LLMConfiguration JSON and into the Keychain. Update LLMConfiguration to NOT store the API key; instead read it from SecureStorage at runtime.
4. Extract all recurrence-rule parsing logic from both `CalendarSyncService` and `ScheduleView` into a new standalone `RecurrenceRuleParser` enum with methods: `parse(from:)`, `stringify(_:)`, and `matches(date:ruleString:startDate:)`. Write unit tests for it.
5. Create a `PriorityTheme` or similar centralized color/theme utility to eliminate duplicated priority color mapping across views. Enforce usage of the existing `DateFormatters` utility and remove all inline DateFormatter instantiations.

Constraints:
- Use modern Swift (Swift 5.9+) and SwiftUI.
- Do NOT change any UI behavior or navigation flow.
- Do NOT modify model properties unless necessary for the Keychain migration.
- Remove all `print()` statements from production code (gate them with `#if DEBUG` or delete them).
- Replace all forced unwraps (`!`) you encounter with safe optional binding.
```

### Prompt B: Phase 1 — Data Layer & Repository Pattern

```
Refactor the data and service layer of the "Andrew Self Management App" to a protocol-based Repository architecture.

Tasks:
1. Define Repository protocols: `TaskRepository`, `ScheduleRepository`, `JournalRepository`, `ProjectRepository`, `CalendarRepository`, `HealthRepository`, `LLMClientProtocol`.
2. Implement concrete SwiftData repositories (e.g., `SwiftDataTaskRepository`, `SwiftDataJournalRepository`) that encapsulate all `modelContext` operations. All save/delete methods must throw `AppError` instead of silently failing.
3. Break down `CalendarSyncService` (621 lines) into:
   - `EventKitCalendarRepository`: handles EventKit auth, CRUD, and fetching.
   - `CalendarSyncOrchestrator`: coordinates two-way sync logic using the repository.
   Use dependency injection instead of the `CalendarSyncService.shared` singleton.
4. Refactor `SleepDataManager` into `HealthKitSleepRepository`, removing all forced unwraps (`HKObjectType.categoryType(...)`) and returning `Result<SleepData, AppError>`.
5. Refactor `LLMAPIService` into a concrete `LLMClient` conforming to `LLMClientProtocol`, with an injectable `URLSession` for testability.
6. Register the new repositories as SwiftUI Environment values so Views can access them via `@Environment(\.taskRepository)` etc.

Constraints:
- Keep existing SwiftData model schemas unchanged.
- All repository methods must be `async throws` or return `Result`.
- Write at least one unit test per repository using in-memory SwiftData container or mocks.
```

### Prompt C: Phase 2 — ViewModel Layer & State Management

```
Introduce an `@Observable` ViewModel layer to the "Andrew Self Management App" to remove business logic from Views.

Tasks:
1. Create ViewModels for the main tabs:
   - `TaskListViewModel`
   - `ScheduleViewModel`
   - `JournalViewModel`
   - `ProjectListViewModel`
   - `JournalDashboardViewModel`
   Each should be `@Observable` and hold the data arrays, loading states, selected filters, and an `alertItem: AlertItem?`.
2. Create form ViewModels for sheets:
   - `TaskFormViewModel` (used by AddTaskView / EditTaskView)
   - `JournalFormViewModel`
   - `ProjectFormViewModel`
   - `ScheduleFormViewModel`
   These should handle validation (e.g., empty title/content checks) and submission via repositories.
3. Update all main Views to observe their ViewModels instead of embedding filtering/computation logic. Move `@Query` reliance to ViewModels where possible, or have ViewModels accept `@Query` data via `init`.
4. Ensure every ViewModel surfaces errors by setting `alertItem`, and every associated View binds to it with `.alert(item: $viewModel.alertItem)`.
5. Remove any remaining direct `modelContext` manipulation from Views; all mutations must go through ViewModel → Repository.

Constraints:
- Do not alter the visual design or user flow.
- Keep previews working; provide a convenience initializer on each ViewModel that accepts mock repositories.
```

### Prompt D: Phase 3 — View Decomposition & Componentization

```
Decompose the massive View files in the "Andrew Self Management App" into smaller, focused components (max ~250 lines per file).

Tasks:
1. `ScheduleView.swift` (866 lines):
   - Extract `TaskRowCard`, `ScheduleRowCard`, `AllDayScheduleRow` into `Views/Components/`.
   - Extract `ScheduleDetailSheet` and `TaskDetailSheet` into `Views/Sheets/`.
   - Keep only the main list layout and navigation in `ScheduleView`.
2. `AddJournalView.swift` (436 lines):
   - Extract `SleepVisualizationView` and `SleepStageChart` into their own files in `Views/Components/`.
   - Remove the stray `Color(hex:)` extension to a `Utils/Color+Hex.swift` file.
3. `JournalImportView.swift` (631 lines):
   - Extract `CSVParser` and `MarkdownParser` into `Services/Parsers/`.
   - Extract `ParsedJournalEntry` into `Models/`.
   - Extract `DocumentPickerView` into `Views/Components/`.
4. `JournalDashboardView.swift` (446 lines):
   - Extract `StatisticsSection` and `AIAnalysisSection` into their own files.
5. Fix the broken orphaned-schedule alert in `ScheduleView`: the "查看" button currently does nothing. Make it present a sheet/list of orphaned schedules with "Keep" and "Delete" actions.
6. Remove all leftover debug code, unused state variables (e.g., `useManualSleep`), and empty comment lines.

Constraints:
- Preserve all existing behavior and animations.
- Use the existing design system and color utilities created in Phase 0.
```

### Prompt E: Phase 4 — Testing & Polish

```
Harden the "Andrew Self Management App" with tests, safer HealthKit UX, and import conflict handling.

Tasks:
1. Write comprehensive unit tests for:
   - `RecurrenceRuleParser`: daily, weekly with BYDAY, monthly, yearly, interval edge cases, invalid strings.
   - `CSVParser` and `MarkdownParser`: happy paths, malformed rows, empty content, Unicode/Chinese characters.
   - Repository mocks: verify that `TaskRepository.save`, `JournalRepository.delete`, etc. behave correctly.
2. In `JournalImportView`, add duplicate detection based on entry date before importing. Show a confirmation dialog when duplicates are found, allowing the user to skip or overwrite.
3. Improve HealthKit UX: do NOT automatically request HealthKit authorization when `AddJournalView` appears. Instead, show a button "从 Apple Health 读取睡眠数据"; only upon tapping that button should the app request authorization and fetch data.
4. Audit the entire codebase one final time for:
   - Any remaining forced unwraps (`!`)
   - Any remaining `try?` without user-facing error handling
   - Any remaining inline `DateFormatter` instantiations
   - Any `print()` statements not gated by `#if DEBUG`
5. Update `Info.plist` privacy descriptions if needed for HealthKit and calendar access.

Constraints:
- All tests must pass.
- Do not degrade existing functionality.
- Maintain Chinese localization for all user-facing strings.
```

---

## 七、快速参考：最高优先级修复（若不想完整重写）

如果资源有限，无法执行完整重构，请 **至少** 做以下 5 件事，可显著降低崩溃和数据丢失风险：

1. **全局替换 `try? modelContext.save()`** → 使用 `do { try modelContext.save() } catch { ... }` 并在 UI 上提示用户。
2. **移除所有 `!` 强制解包**，尤其是 `SleepDataManager` 中的 HealthKit 类型、`AddJournalView` 中的 `sleepData!`、以及日历日期计算中的 `calendar.date(...)!`。
3. **将 LLM API Key 从 UserDefaults 迁移到 Keychain**。
4. **提取 `RecurrenceRuleParser`** 消除 `CalendarSyncService` 与 `ScheduleView` 的解析逻辑重复。
5. **修复 `showOrphanedSchedules()`** 使其真正展示孤立日程列表，避免用户困惑。

---

*End of Specification*
