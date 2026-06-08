# FocusLoop — iOS View Implementation Contract

This is the **source of truth** for implementing the remaining SwiftUI views. The foundation,
all 12 reusable components, `AppState`, and `RootTabView` already exist and **compile cleanly**
against the iOS 26.5 SDK. Implement your assigned view using ONLY the APIs below. Do **not**
redefine any existing type, component, model, or modifier. Write exactly one file.

Target: iOS 26.5, SwiftUI, Swift language mode 5.0. Views are implicitly `@MainActor`.

---

## Reusable components (exact initializers — use as-is)
```swift
LiquidGlassTabBar(selection: Binding<AppTab>)                       // already used by RootTabView
GlassPrimaryButton(_ title: String, systemImage: String? = nil, isLoading: Bool = false,
                   role: ButtonRole? = nil, action: @escaping () -> Void)
FloatingBrainDumpButton(systemImage: String = "brain.head.profile", action: @escaping () -> Void)
NextActionCard(actionText: String, taskTitle: String? = nil, estimatedMinutes: Int? = nil,
               suggestedFocusMinutes: Int? = nil, onStartFocus: (() -> Void)? = nil)
TaskRow(task: TaskItem, showsChevron: Bool = false, onToggle: (() -> Void)? = nil,
        onTap: (() -> Void)? = nil)
RoutineCard(routine: Routine, onStart: (() -> Void)? = nil)
EnergyChip(energy: EnergyLevel, compact: Bool = false)
FocusTimerRing(progress: Double, timeText: String, subtitle: String? = nil, lineWidth: CGFloat = 18)
CoachBubble(message: CoachMessage)
QuickPromptChip(_ title: String, systemImage: String? = nil, action: @escaping () -> Void)
InsightMetricCard(title: String, value: String, caption: String? = nil, systemImage: String,
                  tint: Color = Theme.accent)
ConsentSheet(onDecision: @escaping (Bool) -> Void)   // RootTabView presents this; you don't need it
```

## Design-system modifiers / tokens
```swift
.contentCard(padding: CGFloat = 16, cornerRadius: CGFloat = 24, fill: Color = secondarySystemGrouped)
.glassPanel(cornerRadius:tint:interactive:)   // glass surfaces only
.glassCapsule(tint:interactive:)
Theme.accent
Theme.Spacing.xs/s/m/l/xl/xxl   (4/8/12/16/24/32)
Theme.Radius.card/chip/button/sheet
```
**Glass rules:** glass ONLY on tab bar, FABs, input toolbars, modal sheets, segmented controls,
primary/interactive buttons (the components above already do this). Content cards use
`.contentCard()` and stay solid + readable. Don't put glass on content cards.

## Models (SwiftData @Model — read/write via modelContext)
```swift
TaskItem(title:String, notes:String="", isDone:Bool=false, estimatedMinutes:Int=10,
         energy:EnergyLevel = .medium, context:TaskContext = .other, bucket:PlanBucket?=nil,
         priorityRank:Int=0, dueAt:Date?=nil)
   // props: id, title, notes, isDone, createdAt, dueAt?, estimatedMinutes, energy, context,
   //        bucket(PlanBucket?), priorityRank, steps:[TaskStep]
TaskStep(title:String, isDone:Bool=false, estimatedMinutes:Int=5, energy:EnergyLevel = .low,
         context:TaskContext = .other, order:Int=0)   // props incl. task:TaskItem?
Routine(name:String, symbol:String="sparkles", scheduleDescription:String="", isActive:Bool=true,
        stepTitles:[String]=[], lastCompletedAt:Date?=nil)
FocusSession(taskTitle:String, stepTitle:String?=nil, plannedMinutes:Int=10, completedMinutes:Int=0,
             startedAt:Date=Date(), endedAt:Date?=nil, wasCompleted:Bool=false, distractionCount:Int=0)
CoachMessage(role:String, content:String, createdAt:Date=Date(), isSafetyMessage:Bool=false)
   // computed: isUser:Bool  (role == "user")
UserProfile(userId:String)   // props: userId, aiConsentGranted, consentVersion?, onboardingComplete,
                             //        preferredFocusMinutes, createdAt
```
Enums: `EnergyLevel {.low,.medium,.high}` (label, shortLabel, symbol, tint),
`TaskContext {.home,.work,.school,.errand,.digital,.other}` (label, symbol),
`PlanBucket {.doNow,.schedule,.later,.maybeDelete}` (title, symbol, tint). All `CaseIterable`,
`Identifiable`, `Codable`.

## AppState  — `@Environment(AppState.self) private var appState`
```swift
appState.selectedTab: AppTab
appState.presentingBrainDump: Bool
appState.presentingConsent: Bool
appState.pendingFocusPreset: FocusPreset?      // consume on .onAppear, then set to nil
appState.pendingCoachPrompt: String?           // consume on .onAppear, then set to nil
appState.userId: String
appState.aiConsentGranted: Bool
appState.canUseAI: Bool
appState.backend: any BackendServicing
appState.startFocus(FocusPreset)   // routes to Focus tab
appState.askCoach(String)          // routes to Coach tab, prefilled
appState.log(AnalyticsEvent)
FocusPreset(taskTitle:String, stepTitle:String?, minutes:Int, taskID:UUID?)
```
To bind to AppState fields in a view, use `@Bindable var appState = appState`.

## Backend (call `appState.backend`, all `async throws` except logEvent)
```swift
try await appState.backend.breakdown(brainDump:String, context:TaskContext?, energy:EnergyLevel?,
                                     userId:String) -> BreakdownResponseDTO
try await appState.backend.organize(brainDump:String, userId:String) -> OrganizeResponseDTO
try await appState.backend.coach(messages:[CoachMessageDTO], userId:String) -> CoachResponseDTO
try await appState.backend.recordConsent(granted:Bool, userId:String)
try await appState.backend.deleteUserData(userId:String)
await appState.backend.logEvent(AnalyticsEvent, userId:String)
```
DTOs:
```swift
BreakdownResponseDTO { breakdown:BreakdownDTO, flagged:Bool, safetyMessage:String? }
BreakdownDTO { summary, nextTinyAction:String, estimatedTotalMinutes:Int, suggestedFocusMinutes:Int,
               steps:[BreakdownStepDTO], reminderSuggestions:[ReminderSuggestionDTO], safetyNote:String }
BreakdownStepDTO { title:String, estimatedMinutes:Int, energyLevel:EnergyLevel, context:TaskContext } // Hashable
ReminderSuggestionDTO { title:String, suggestedTimeDescription:String } // Hashable
OrganizeResponseDTO { groups:OrganizeGroupsDTO, flagged:Bool, safetyMessage:String? }
OrganizeGroupsDTO { doNow,schedule,later,maybeDelete:[OrganizeItemDTO]; func items(for:PlanBucket) }
OrganizeItemDTO { id:String(=title), title:String, reason:String?, estimatedMinutes:Int?, energyLevel:String? } // Identifiable, Hashable
CoachMessageDTO { role:String, content:String }
CoachResponseDTO { reply:String, flagged:Bool, safetyMessage:String?, crisis:Bool }
enum AnalyticsEvent { .appOpened,.taskStarted,.focusSessionStarted,.routineAttempted,.planOrganized,.coachMessageSent }
```

## Services
```swift
await NotificationManager.requestAuthorization() -> Bool
await NotificationManager.scheduleReminder(title:String, body:String, after:TimeInterval)
await NotificationManager.scheduleReminder(title:String, body:String, at:Date)
Haptics.tap() / Haptics.success() / Haptics.soft()
```

## Cross-view rules (so files integrate)
- View initializers (do not change):
  `TodayView()`, `PlanView()`, `BrainDumpView()`, `CoachView()`, `InsightsView()`,
  `SettingsView()`, `OnboardingView()` — no args.
  `FocusTimerView(preset: FocusPreset? = nil)`.
  `TaskBreakdownView(response: BreakdownResponseDTO, sourceTitle: String)`.
  `RootTabView` already exists — never redefine it.
- **AI gate:** before ANY `appState.backend` AI call (breakdown/organize/coach) do:
  `guard appState.canUseAI else { appState.presentingConsent = true; return }`.
  (RootTabView records the decision; the user simply taps the action again afterward.)
- Use `appState.userId` for backend calls.
- Start a focus session anywhere: `appState.startFocus(FocusPreset(taskTitle:..., stepTitle:...,
  minutes:..., taskID:...))`.
- Brain dump FAB → `appState.presentingBrainDump = true`.
- "I'm overwhelmed" → `appState.askCoach("I'm feeling overwhelmed and don't know where to start.")`.
- Each top-level tab view (Today/Plan/Focus/Coach/Insights) wraps its content in its **own**
  `NavigationStack` with a `.navigationTitle`. The floating tab bar is already handled by
  RootTabView (bottom safe-area inset) — do NOT add extra bottom padding for it.
- BrainDumpView is presented as a sheet; give it a `NavigationStack` and push
  `TaskBreakdownView(response:sourceTitle:)` via `.navigationDestination`.

## Quality bar (every view)
- **Accessibility:** VoiceOver labels on controls/images; `accessibilityLabel`/`Value`/`Hint`
  where useful; decorative images `.accessibilityHidden(true)`.
- **Dynamic Type:** only semantic fonts (`.title`, `.headline`, `.body`, `.caption`…); never a
  hardcoded tiny font; allow text to wrap (`.fixedSize(horizontal:false, vertical:true)`).
- **Dark mode:** use system colors / Theme; no hardcoded black/white backgrounds.
- **Reduce Motion:** gate non-essential animation with
  `@Environment(\.accessibilityReduceMotion) private var reduceMotion`.
- **Copy:** short, warm, non-judgmental, no shame, no "failed streak" — say "Restart today".
- **Async:** show a `ProgressView` while awaiting; wrap calls in `do/catch` and show a gentle
  inline message on error (no crashes, no force-unwraps of network data).
- **Empty states:** use `ContentUnavailableView` with warm copy.

## Previews (REQUIRED in every file)
Provide **four** `#Preview`s: Light, Dark, Large Text, and a compact device. Inject dependencies:
```swift
#Preview("Light") {
    <YourView>()
        .environment(AppState(backend: MockBackendService()))
        .modelContainer(SampleData.previewContainer())
}
#Preview("Dark") { /* same, add */ .preferredColorScheme(.dark) }
#Preview("Large Text") { /* same, add */ .environment(\.dynamicTypeSize, .accessibility2) }
#Preview("Compact") { /* same, add */ .previewDevice("iPhone SE (3rd generation)") }
```
For `FocusTimerView`/`TaskBreakdownView` (which take args), pass sample args, e.g.
`FocusTimerView(preset: FocusPreset(taskTitle: "Reply to landlord", stepTitle: "Open the email", minutes: 10, taskID: nil))`
and build a sample `BreakdownResponseDTO` inline for `TaskBreakdownView`.
