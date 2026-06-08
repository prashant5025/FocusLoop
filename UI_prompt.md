You are a senior iOS 26.5 SwiftUI designer and engineer.

Build the UI for an app called FocusLoop using SwiftUI.

The UI must feel native to iOS 26.5 and use the Liquid Glass design direction in a restrained, accessibility-first way.

Product:
FocusLoop is an ADHD-friendly self-management app that helps users turn overwhelm into one clear next action. It includes Today, Plan, Focus, Coach, and Insights tabs.

Technical requirements:
- SwiftUI
- iOS 26.5 target
- SwiftData for local persistence
- UserNotifications for reminders
- SF Symbols
- Dynamic Type
- VoiceOver labels
- Dark mode
- Reduce Motion support
- No hardcoded tiny fonts
- No web-style UI

Design requirements:
- Use Liquid Glass-style effects only for:
  - bottom tab bar
  - floating action buttons
  - input toolbar
  - modal sheets
  - segmented controls
  - primary interactive buttons
- Do not apply glass to every content card.
- Content cards must remain highly readable.
- Use Apple system colors where possible.
- Use one brand accent color.
- Use large rounded cards.
- Keep the UI calm, spacious, and minimal.

Create these SwiftUI views:
1. RootTabView
2. TodayView
3. PlanView
4. BrainDumpView
5. TaskBreakdownView
6. FocusTimerView
7. CoachView
8. InsightsView
9. SettingsView
10. OnboardingView

Create reusable components:
- LiquidGlassTabBar
- GlassPrimaryButton
- FloatingBrainDumpButton
- NextActionCard
- TaskRow
- RoutineCard
- EnergyChip
- FocusTimerRing
- CoachBubble
- QuickPromptChip
- InsightMetricCard
- ConsentSheet

TodayView layout:
- Greeting header
- Next tiny action card
- Start focus button
- Top 3 tasks
- Active routine card
- Brain dump floating button
- “I’m overwhelmed” support button

PlanView layout:
- Brain dump input
- AI organize button
- AI result cards grouped into Do now, Schedule, Later, Maybe delete

FocusTimerView layout:
- Minimal full-screen timer
- Task title
- Tiny step
- Large countdown
- Pause button
- I got distracted button
- Completion sheet

CoachView layout:
- Chat messages
- Quick prompt chips
- Text input bar with Liquid Glass style
- AI safety disclaimer in settings, not repeated on every message

InsightsView layout:
- Weekly summary cards
- Focus sessions started
- Tasks started
- Best focus time
- Common blockers
- Weekly reflection

Copy style:
- Short
- Warm
- Non-judgmental
- ADHD-friendly
- No shame
- No “failed streak”
- Use “Restart today” instead

Use sample mock data so every screen renders beautifully in previews.

Also include:
- Light mode previews
- Dark mode previews
- Large text previews
- iPhone compact and large screen previews
