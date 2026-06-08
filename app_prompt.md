You are a senior iOS product designer, SwiftUI engineer, AI product architect, and mental-health safety reviewer.

Build an iOS app called FocusLoop.

Product positioning:
FocusLoop is a non-diagnostic ADHD-friendly self-management app for adults 18+. It helps users reduce overwhelm, break tasks into tiny steps, build routines, start focus sessions, and reflect on progress. It is not a medical device, not therapy, not a diagnostic tool, and must not make treatment or cure claims.

Primary user problem:
Users struggle with task initiation, time blindness, forgetfulness, overwhelm, procrastination, inconsistent routines, and shame after missing plans.

Core product promise:
“Turn overwhelm into one clear next action.”

Design principles:
1. One primary action per screen.
2. Calm, low-clutter interface.
3. Large readable typography.
4. Support Dynamic Type and accessibility.
5. No shame-based streaks.
6. Always allow restart.
7. Reduce decisions.
8. Use short copy.
9. Prefer visual cards, checklists, timers, and gentle prompts.
10. Avoid overwhelming dashboards.

Main navigation:
Use a bottom tab bar with:
1. Today
2. Plan
3. Focus
4. Coach
5. Insights

Core screens:

1. Onboarding
- Explain that the app is for focus, planning, and routine support.
- State clearly: “FocusLoop does not diagnose or treat ADHD.”
- Ask the user’s goals:
  - Start tasks
  - Remember routines
  - Manage overwhelm
  - Focus better
  - Plan my day
  - Reduce procrastination
- Ask preferred focus sprint length:
  - 5 minutes
  - 10 minutes
  - 15 minutes
  - 25 minutes
- Ask notification permission only after explaining the benefit.
- Ask AI consent before sending user-entered text to AI.

2. Today screen
- Header: “What needs your attention now?”
- Show one “Next Action” card.
- Show today’s top 3 tasks only.
- Show current routine checklist if active.
- Show “Start 10-min focus” button.
- Show “Brain dump” quick capture button.
- Include “I’m overwhelmed” button that opens the AI coach.

3. Plan screen
- Brain dump input.
- AI turns brain dump into:
  - tiny tasks
  - suggested order
  - estimated time
  - optional reminders
- User can accept, edit, or reject each AI suggestion.
- Tasks should have:
  - title
  - next_action
  - estimated_minutes
  - energy_level: low, medium, high
  - context: home, work, school, errand, digital
  - due_date optional
  - reminder optional

4. Focus screen
- Timer options: 5, 10, 15, 25 minutes.
- Before starting, ask: “What is the tiny step?”
- During focus, show only:
  - task name
  - timer
  - pause button
  - “I got distracted” button
- When user taps “I got distracted,” respond with:
  - “That happens. Come back to the next tiny step.”
- After focus, ask:
  - Done
  - Partly done
  - Not started
- Then suggest next action or break.

5. Coach screen
- AI coach chat.
- The coach should help with:
  - task breakdown
  - prioritization
  - planning
  - emotional overwhelm
  - procrastination
  - routines
  - reflection
- The coach must be concise, warm, and non-judgmental.
- The coach must not diagnose, treat, or provide medication advice.
- The coach asks at most one question at a time.
- The coach should usually end with one suggested next action.

6. Insights screen
- Show weekly patterns:
  - best focus time
  - completed focus sessions
  - routines attempted
  - most common blockers
  - tasks started, not just tasks completed
- Use positive, shame-free language.
- Replace “You failed your streak” with “Restart today.”
- Include weekly reflection:
  - What helped?
  - What got in the way?
  - What is one small adjustment?

Data models:
Create Swift models for:
- UserProfile
- TaskItem
- Routine
- RoutineStep
- FocusSession
- CoachMessage
- WeeklyInsight
- NotificationPreference
- AIConsentStatus

Suggested Swift data model fields:

TaskItem:
- id: UUID
- title: String
- nextAction: String
- notes: String?
- status: notStarted, inProgress, done, skipped
- estimatedMinutes: Int
- energyLevel: low, medium, high
- context: home, work, school, errand, digital
- dueDate: Date?
- reminderDate: Date?
- createdAt: Date
- updatedAt: Date

Routine:
- id: UUID
- title: String
- timeOfDay: morning, afternoon, evening, custom
- steps: [RoutineStep]
- isActive: Bool
- createdAt: Date

FocusSession:
- id: UUID
- taskId: UUID?
- plannedMinutes: Int
- actualMinutes: Int
- status: completed, paused, abandoned
- startedAt: Date
- endedAt: Date?
- distractionCount: Int

AI architecture:
- The iOS app must never contain the OpenAI API key.
- The app sends AI requests to a secure backend.
- The backend calls the OpenAI API.
- Store only the minimum data needed.
- Allow users to delete AI chat history.
- Ask for explicit consent before sending journal, task, or routine text to AI.
- Use structured JSON responses for AI task breakdowns.

AI functions:
1. break_down_task
2. organize_brain_dump
3. suggest_focus_plan
4. create_routine
5. generate_weekly_reflection
6. coach_overwhelm

AI safety:
- The AI must not diagnose ADHD.
- The AI must not provide medication advice.
- The AI must not tell users to stop or change prescriptions.
- If user mentions self-harm, suicide, abuse, medical emergency, psychosis, or danger, respond with supportive crisis guidance and encourage immediate professional/emergency help.
- The AI should recommend a licensed professional for clinical concerns.
- The AI should never claim the app replaces therapy, coaching, or medical care.

UI style:
- Native iOS SwiftUI.
- Soft, calm, modern interface.
- Large cards.
- Rounded corners.
- Minimal text.
- Clear visual hierarchy.
- Bottom tab navigation.
- Support dark mode.
- Support Dynamic Type.
- Support VoiceOver.
- Avoid distracting animations.
- Use haptics only gently.
- Use one accent color consistently.

Deliverables:
1. Product requirements document.
2. Information architecture.
3. User flows.
4. SwiftUI screen-by-screen implementation.
5. Reusable SwiftUI components.
6. Local data persistence plan using SwiftData.
7. Backend API contract for AI.
8. JSON schemas for AI responses.
9. App privacy and safety checklist.
10. MVP development roadmap.

Build the MVP first with:
- Onboarding
- Today dashboard
- Brain dump to task breakdown
- Focus timer
- Basic AI coach
- Local task storage
- Notification reminders
- Settings with privacy, AI consent, and delete data options

Do not add social networking, public profiles, leaderboards, addictive gamification, or clinical diagnosis features.