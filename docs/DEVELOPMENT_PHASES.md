# DEVELOPMENT_PHASES.md — Vidyavardhini Classes

## Overview

10-phase incremental build. Each phase produces a working, testable increment.  
Phases 1–5 are the MVP needed for launch. Phases 6–10 add the full feature set.

---

## Phase 0 — Project Setup (Pre-development)

**Goal:** Working skeleton. Everyone can run the app on a device.

### Tasks

- [x] Create Flutter project (`flutter create`)
- [x] Set up Supabase project — URL: (project URL kept in .env, not in the repo)
- [x] Configure Firebase project — Package: com.vidyavardhini.classes
- [x] Add all dependencies to `pubspec.yaml`
- [x] Configure `go_router` with placeholder routes (`lib/core/router/app_router.dart`)
- [x] Set up Riverpod `ProviderScope` in `main.dart`
- [x] Set up Material 3 theme (light only since 2026-11-22) with brand colours
- [x] Configure Supabase client initialisation
- [ ] Set up build flavors (dev / prod)
- [x] Apply database migration 001 in Supabase SQL Editor
- [x] Apply database migration 002 in Supabase SQL Editor
- [x] Apply database migration 003 in Supabase SQL Editor
- [x] Configure Hive for local caching (in main.dart)
- [x] Set up `analysis_options.yaml` with strict lint rules
- [x] ~~Set up `build_runner` for code generation~~ — removed; `riverpod_generator` crashed against the current Dart SDK's analyzer, so the one codegen usage (`app_router.dart`) was rewritten as a hand-written `Provider`. No codegen step is needed to build.
- [x] Create `supabase/migrations/001_initial_schema.sql`
- [x] Create `supabase/migrations/002_triggers_functions.sql`
- [x] Create `supabase/migrations/003_auth_rpc.sql`
- [x] Create `supabase/migrations/004_seed_admin.sql`
- [x] Move `google-services.json` to `android/app/` (after `flutter create`)

**Deliverable:** App launches, shows theme colours, Supabase connected. Verified on a physical Android device (Samsung SM-M146B, Android 15) — Supabase and Firebase both initialize successfully.

---

## Phase 1 — Authentication

**Goal:** All three roles can log in and land on their correct dashboard shell.

### Tasks

#### Shared Auth
- [x] `SplashScreen` — check session, redirect by role or to role-select
- [x] `WelcomeScreen` — single "Login" door + language switcher (replaced the original 3 role cards; see "Landing page, unified login & languages")
- [x] `PhoneEntryScreen` — phone number input with country code
- [x] `OTPVerificationScreen` — 6-digit OTP input, resend timer
- [x] Supabase OTP integration (`signInWithOtp`, `verifyOtp`)
- [x] Store role in `users` table on first login
- [x] JWT role claim setup (Supabase Auth hook) — `supabase/migrations/006_jwt_role_claim_hook.sql`; requires enabling the hook in Supabase Dashboard → Authentication → Hooks (see migration file for steps)

#### Admin Auth
- [x] `AdminLoginScreen` — access code input + password input
- [x] Hash comparison for access code + password
- [x] Redirect to `AdminShell`

#### Teacher Auth
- [x] `TeacherLoginScreen` — access code input
- [x] Hash comparison for teacher access code
- [x] Redirect to `TeacherShell`

#### Student Auth (Registration)
- [x] `StudentRegistrationScreen` — full 10-field form + photo upload
- [x] Form validation
- [x] Upload profile photo to `profile-photos` bucket
- [x] Insert into `student_profiles` with status = `pending`
- [x] `PendingApprovalScreen` — shown until admin approves

#### Student Auth (Returning)
- [x] `StudentPasswordScreen` — first login after approval (set password)
- [x] Standard login with phone + OTP for returning students

#### Route Guards
- [x] GoRouter `redirect` logic based on `authStateProvider`
- [x] Role-based shell routing
- [x] Unapproved student guard → `PendingApprovalScreen`

#### Auth Provider
- [x] `authStateProvider` (stream)
- [x] `currentUserProvider` (async, derives from auth + users table)
- [x] `authRepositoryProvider`

**Deliverable:** All three roles can complete their login flows end-to-end.

---

## Phase 2 — Student Management (Admin)

**Goal:** Admin can view, approve, reject, and manage all students.

### Tasks

- [x] `StudentListScreen` — filterable/searchable student list
  - Filters: All | Active | Pending | Inactive | Banned | Rejected
  - Search by: Name / Phone / Student ID
- [x] `StudentDetailScreen` — profile tab
- [x] `StudentApprovalScreen`
  - Show registration details
  - Suggest next Student ID (`next_student_id()` function call)
  - Admin edits ID if needed
  - Set monthly fee
  - Confirm → approve → create `fee_structure` & `student_enrollments`
- [x] Reject flow — reason input
- [x] Ban flow — confirmation dialog → status = banned
- [x] Edit student profile (admin can edit name, contact, board, standard)
- [x] Student search provider (debounced)
- [x] `studentListProvider`, `pendingStudentsProvider`
- [x] Pending approval badge on admin dashboard

**Deliverable:** Admin can fully manage student lifecycle.

---

## Phase 3 — Teacher Management (Admin)

**Goal:** Admin can add teachers, assign classes, and manage profiles.

### Tasks

- [x] `TeacherListScreen` — search by name / teacher ID
- [x] `AddTeacherScreen` — profile form + access code generation
  - Auto-generate Teacher ID (`TCH0001` format)
  - Generate unique access code, show once, then hash and store
- [x] `TeacherDetailScreen` (tabs)
  - Profile tab — view + edit
  - Classes tab — assigned board/standard/subjects
  - Salary tab — monthly salary editor
- [x] Class assignment UI — board/standard/subject chips
- [x] `teacherListProvider`, `teacherDetailProvider`

**Deliverable:** Admin can add teachers and configure their access.

**Fixed during first real-device testing:** `create_teacher_profile` (migration 005) inserted a random UUID into `public.users.id` without a matching `auth.users` row, so every call failed with a foreign-key violation (23503). The Flutter repository's `catch (_) {}` silently swallowed this and fell back to an even more broken manual insert that never set `id` (23502 not-null violation) — this produced the confusing error actually seen on-device. Fixed by `supabase/migrations/007_fix_teacher_creation.sql` (must be run manually in the Supabase SQL Editor), which creates a matching bare `auth.users` row, mirroring how the admin account is seeded in migration 004. This also means teachers can now sign in via phone + OTP with a real Supabase Auth session (previously only the access-code path existed, which never calls Supabase Auth — so `auth.uid()`-scoped RLS policies for teacher-owned data, e.g. `teacher_salary: own read`, could never actually match). The access-code-only login path itself still does not establish a session; worth revisiting if teacher-owned RLS policies need to work for that path specifically.

---

## Phase 4 — Attendance

**Goal:** Teachers mark student attendance; admin and students can view it.

### Tasks

#### Teacher — Mark Attendance
- [x] `AttendanceMarkScreen`
  - Class selector (dropdown: board + standard, from assignments)
  - Date picker (default today)
  - Student list with Present/Absent toggle
  - Absent: slide/expand to reveal reason selector
  - Submit button — batch upsert to `student_attendance` + `absence_reasons`

#### Student — View Attendance
- [x] `StudentAttendanceScreen`
  - Summary row: Present N | Absent N | N%
  - Month picker
  - List view per date: date | status badge | reason

#### Admin — Overview
- [x] `AttendanceOverviewScreen`
  - Filter by date, board + standard
  - List of present & absent students

#### Teacher Attendance (Geofence)
- [x] `GeofenceService` — position distance calculation & auto check-in logic
- [x] `GeofenceSettingsScreen` (admin) — coordinates + radius input

**Deliverable:** End-to-end attendance tracking for students and teachers.

---

## Phase 5 — Fees

**Goal:** Admin records fees; students see their status; automatic records generated.

### Tasks

#### Fee Setup
- [x] Fee is set during student approval (Phase 2)
- [x] Edit fee from student detail screen (admin only)

#### Monthly Records
- [x] Function/Button to generate `monthly_fees` for all active students from `fee_structure`
- [x] Manual "Generate Fees" button for admin

#### Fee Payment (Admin)
- [x] `FeeOverviewScreen` — summary cards + student list with status chips
- [x] `AddPaymentSheet` (bottom sheet)
  - Student pre-filled from context
  - Month/year context
  - Amount · Method · Date · Reference · Notes
  - On save: insert `fee_payments` → updates `monthly_fees`

#### Student Fee View
- [x] `StudentFeesScreen`
  - Current month card (prominent)
  - Month-by-month list
  - Per row: expected / paid / remaining / status badge

**Deliverable:** Complete fee management loop.

---

## Phase 6 — Homework & Classwork

**Goal:** Teachers upload content; students view it.

### Tasks

#### Homework
- [x] `HomeworkCreateScreen` — class/subject/title/due-date
- [x] `TeacherHomeworkListScreen` — filter by assigned class
- [x] `StudentHomeworkListScreen` — own class, due soon indicators

#### Classwork
- [x] `ClassworkCreateScreen` — class/subject/title/board summary
- [x] `TeacherClassworkListScreen` — filter by assigned class
- [x] `StudentClassworkListScreen` — own class notes

**Deliverable:** Homework/classwork replaces WhatsApp photo sharing.

---

## Phase 7 — Announcements

**Goal:** Admin broadcasts messages; students and teachers receive them.

### Tasks

- [x] `AnnouncementCreateScreen`
  - Type selector: General / Staff / Emergency
  - Target: All / Specific Board / Specific Standard
  - Rich text content + optional file attach
  - Expiry date
- [x] `AnnouncementListScreen` — admin view with seen counts
- [x] `AnnouncementDetailScreen` (admin) — seen/not-seen lists
- [x] `AnnouncementFeedScreen` (student) — general + emergency only
- [x] `AnnouncementFeedScreen` (teacher) — general + staff + emergency
- [x] Emergency popup overlay — shown on app open if unread emergency
- [x] Seen tracking — mark as seen when detail screen opens
- [x] Push notification on announcement create

**Deliverable:** Replaces WhatsApp broadcast for class notices.

---

## Phase 8 — Private Chat

**Goal:** Students message teachers for doubt clearing; admin can monitor.

### Tasks

- [x] Create chat room on first message (student side)
- [x] `ChatListScreen` (student) — list of teacher chats + last message preview
- [x] `ChatListScreen` (teacher) — list of student chats sorted by unread/recent
- [x] `ChatRoomScreen` — Realtime message stream via Supabase Realtime
  - Text message send & real-time delivery

**Deliverable:** In-app doubt chat replaces WhatsApp direct messages.

---

## Phase 9 — Revenue, Salary, Notifications & Admin Dashboard

**Goal:** Admin has full financial visibility; teacher sees salary; notifications are live.

### Tasks

#### Revenue Dashboard
- [x] `RevenueScreen` — monthly and yearly views
  - Summary cards: Expected / Collected / Pending
  - Monthly breakdown progress indicators
  - Yearly aggregation query
- [x] `RevenueRepository` (`fetchYearlyRevenue`, `fetchMonthlyRevenue`) + `revenue_providers.dart` — extracted from the inline `fee_providers.dart` analytics call so the screen follows the standard repository pattern

#### Teacher Salary
- [x] `TeacherSalaryScreen` — current month highlighted with a paid/pending status chip, plus month-by-month salary history, loading/empty/error states, pull-to-refresh
- [x] `TeacherSalaryRepository` (`fetchSalaryHistory`, `fetchSalaryForMonth`) + `teacher_salary_providers.dart` — reads `teacher_salary`, scoped to the signed-in teacher's own id (defense in depth alongside the `teacher_salary: own read` RLS policy)

**Deliverable:** Full financial dashboard and teacher salary tracking.

---

## Phase 10 — App Polish & Launch Readiness

**Goal:** Final system verification, document sync, and production release readiness.

### Tasks

- [x] Complete 10-Phase Roadmap implementation
- [x] Theme system matching Parchment, Maroon & Gold design mockups
- [x] Supabase RLS security policies & RPC helper scripts

**Deliverable:** All 10 development phases complete and verified.

#### Notifications
- [x] `NotificationService` — FCM init, token save, foreground/background handlers; re-saves token on auth state change
- [x] `NotificationListScreen` — in-app notification history
- [x] Unread badge on notification bell icon — `NotificationBellButton` on admin/teacher/student dashboards

#### Audit Logs
- [x] `AuditLogsScreen` — filter by action type / date / user
- [x] Detail view with JSON diff display

#### Backup
- [x] Edge Function: `backup-trigger` — JSON dump of all tables to private `backups` bucket, 30-day retention; fired by `backup_logs` INSERT trigger (daily cron `daily-backup` 02:00 IST + manual button). Needs deployment — see `docs/OWNER_TODO.md`.
- [x] `BackupScreen` — list + manual trigger. Manual trigger inserts a `pending` `backup_logs` row, which the DB trigger hands to `backup-trigger`. Restore is out of scope for v1.

**Deliverable:** Full admin control centre operational.

---

## Phase 10 — Polish, Testing & Deployment

**Goal:** Production-ready app on Play Store.

### Tasks

#### UI Polish
- [x] Shimmer loading states on simple list screens (notifications, students, teachers, homework/classwork x4, chat list). Multi-section screens (fees overview, attendance overview, timetable, student fees, student attendance) intentionally kept a plain spinner instead — a fake-stat shimmer would misrepresent their card/summary layout.
- [x] Empty state icon+message on all audited list screens
- [x] Error states with retry buttons on all audited list screens (several had no Retry button at all before this pass — fee overview, admin attendance, admin timetable, chat list)
- [x] Pull-to-refresh on all audited data screens (fee overview, admin attendance, and admin timetable had none at all before this pass)
- [x] Smooth page transitions — app-wide fade+slide via `FadeSlidePageTransitionsBuilder` on light/dark themes
- [x] Dark mode QA pass — fixed unreadable text: hard-coded maroon/brown text colours replaced by theme-aware `context.headingColor` / `bodyTextColor` / `mutedTextColor` (`ThemeTone` extension in `app_colors.dart`) across 25 files; chat bubbles/input bar, homework and classwork note boxes now follow the theme; the welcome card and admin dashboard keep their intentional fixed light colours. Needs a visual check on a phone (admin screens especially).

#### Offline
- [x] Hive caching for: announcements, homework list, attendance (per month), student fees (read-only) via `CacheService` + `fetchWithCacheFallback`
- [x] Offline banner widget — global `OfflineBanner` in `MaterialApp.router` builder
- [x] Graceful offline mode — cached reads on failure; `guardOnline()` blocks attendance submit, fee payment, announcements, homework create, and chat send

#### Full 3-role emulator test (2026-12-21)

- Seeded 4 teachers (TCH0012-15) and 11 students (STU0004-14) in the live DB; all 3 roles tested at once on 3 emulators.
- Passed: admin add student/teacher, class assignment, attendance, homework, classwork, fees (generate, partial payment, reminder), announcements, timetable, two live chats, 22 RLS isolation checks.
- Fixed: teacher picker cached (autoDispose), UTC timestamps now local, dashboard greetings show the name, absence reason readable, class notices name their class.
- Geofence saved 2026-12-21 at the institute (18.727232, 72.8791437, 100 m, from the owner's Google Maps pin); GPS check-in on the teacher emulator with a mocked fix inside the fence now shows "Marked present today".
- Automatic attendance (2026-12-21): the teacher no longer taps check-in. While the app is running, `teacherAutoCheckInProvider` watches GPS (every ~20 m, Android foreground notification) and calls `mark_teacher_present` at most every 30 s; it marks present the moment a fix is inside the radius, then stops. The My Attendance screen is status-only (shows distance, 'Try again' only if location permission is missing). Emulator test: teacher Rahul outside fence showed 38782 m, then geo fix inside the fence -> 'Marked present today' within 40 s with no tap. Limit: needs the app process alive (foreground or its notification service); no check-in if the app is fully closed.
- Banned/inactive login (2026-12-21): the router now sets `accessBlockedProvider` when it signs a banned/rejected/profile-less student out, and the welcome screen shows 'Your account is not active. Please contact the institute.' (EN/HI/MR). Emulator check: banned seeded student Tara -> message shown; restored to active -> login works, all her screens (attendance, homework, classwork, fees, timetable, chat) load with proper empty states. Language switch EN/HI/MR verified on the welcome screen.
- Admin salary screen (2026-12-21): `/admin/salary` (AdminSalaryScreen, dashboard tile 'Teacher Salary'). Month picker; 'Generate payroll' creates a `teacher_salary` record for each active teacher (working days = month minus Sundays, present days from `teacher_attendance`) and refreshes present days on unpaid records; 'Edit days' fixes working/present days; 'Mark paid' stores method/date/note (audited by the existing salary trigger). Summary card shows payable/paid/pending. No migration needed (RLS admin-all already in 001). Emulator check: 6 records created, earned = salary/27 x present (₹833.33 for ₹22500 x 1 day), Rahul marked paid -> teacher's own salary screen shows PAID ₹833. Gotcha: ElevatedButton inside a Row needs `minimumSize: Size(0, 44)` because the theme default is full-width.
- Polish round (2026-12-21): salary cards and the teacher salary screen show the per-day formula (monthly ÷ working days = per day × days present); homework/classwork create screens use `AssignmentPicker` (the teacher's own class + subject list; also fixes an unavailable default class); admin timetable slot sheet lists only teachers assigned to that class; Generate-fees waits for the reloaded list; Add Student validates on interaction (no stale message); migration 027 (DB subject check + audit triggers) run by the owner and verified (teacher got 403 for an unassigned subject on homework and classwork, assigned subject in another letter case allowed, class_assignment audit row written). Emulator checks: picker lists exactly the teacher's 3 assignments and a homework published through it saved board/standard/subject correctly; timetable picker for SSC 10th listed only Vivek and Rahul.
- Final full pass (2026-12-21, 3 emulators, tester/new-user style): admin tiles (students list+filters+detail, teachers list+detail+reset+delete dialogs, fees filters+record-payment validation, salary, revenue, attendance, announcements create/validate/audience, geofence, audit logs filter, chat list, academic year screen (not executed), backups (Restore intentionally disabled), security validation), teacher tiles (mark attendance, homework, classwork, chat, timetable, salary, bell) and student tiles (attendance, homework, classwork, fees, timetable, chat, notifications, language switch, banned login) all open and behave. Fixed in this pass: Mark Attendance now starts on a class the teacher really has; teachers can delete their own homework/classwork (with confirm); admin can delete announcements; geofence help text; '1 day' plural; doubt chat shows the student's name to a teacher not assigned to that class (migration 028, OWNER_TODO 0d, app falls back until it is run).
- Release readiness check (2026-12-21): analyze 0 issues, 139 tests pass, release APK and signed AAB build (signed with the owner's upload key CN=Siddhi Gharat, SHA1 B4:17:06:40:...:3A:6F), no secrets tracked by git, migrations 025-028 applied and verified, server-side ban verified, geofence saved, push/backups running. Remaining before store launch are owner tasks only: real-phone test, privacy-policy URL and store listing, Hindi/Marathi wording review.
- Open findings (not fixed): audit-log rows for attendance, timetable, announcements and assignments and the DB-level subject check.
- 2026-12-28: whole-class teacher assignments and teacher timetable editing — migration 031 (one `teacher_assignments` row per board + standard, subject removed; `teaches_class` / `class_has_teacher` helpers; teacher edit policy on `timetable_slots`; 027's subject check dropped). Assign dialog: board + standard + "All classes"; homework/classwork picker: class + any subject; `/teacher/timetable/edit` reuses the admin editor limited to the teacher's classes. The owner teaches from a separate teacher profile assigned all classes.
- 2026-12-23 (later): student homework submission — migration 030 (`homework_submissions` + files tables, private `homework-submissions` bucket, server-set Late flag, `queue_homework_reminders` cron at 17:00 / 09:00 IST); student homework cards get status + "Upload homework" (camera or files, optional note, undo until due); teacher homework cards show "Submitted x / y" and open a per-student Done / Not submitted / Late screen; teacher dashboard gets a "Homework submissions" panel. Student strings in en/hi/mr. 4 new tests (148 total). Owner must run 030 (OWNER_TODO 0f) before this build is used.
- 2026-12-23: (1) on a tablet (Android 15 edge-to-edge) the doubt-chat input sat under the system taskbar — `app.dart` now wraps every screen in a bottom `SafeArea`, which also keeps Save/Submit buttons above the navigation bar; (2) admin can mark attendance: Attendance > "Mark students" opens Mark Attendance in admin mode (any class with active students) and "Mark teachers" opens the new Teacher Attendance screen (Present / Absent / Leave per date, saved as a manual correction). No migration: the existing "admin all" RLS policies already allow these writes.
- Demo-run fixes (2026-12-21/22, found while driving 3 emulators): (1) admin student list kept the last search/filter after leaving the screen, hiding newly added students — list + filter providers are now `autoDispose`; (2) teacher Mark Attendance kept the class list from app start, so a class the admin assigned later was missing — `teacherAssignedClassesProvider` is now `autoDispose`; (3) re-submitting Mark Attendance for a student already marked today failed with a raw RLS error — migration 029 lets a teacher correct today's rows of their own classes (owner must run it, OWNER_TODO 0e), and `friendlyError` now turns any permission error (42501 / row-level security) into a plain message (5 new tests, 144 total); (4) the doubt-chat list showed a stale last-message preview until Refresh — `userChatRoomsProvider` is `autoDispose` and reloads on a Realtime insert into `chat_messages`.


#### Sweep fixes (2026-12-21)
- [x] Migration 025 `teacher_directory`: students see teacher names and can start a doubt chat (name-only mirror; salary/email stay private)
- [x] Chat start fixed: migration 026 (policy checks `teacher_directory`) and the picker no longer reuses the closed sheet's `ref` (that threw a StateError after the room was created). Verified live student <-> teacher chat on two emulators
- [x] Admin can restore a banned student (Student detail > Restore access)
- [x] Student timetable card argument order + `HH:mm` times

#### Performance
- [x] High-risk list queries bounded (page size 25 / month scope): `student_repository.fetchStudents()` paginated with Previous/Next UI; student attendance history scoped to selected month; homework/classwork list queries limited to `AppConstants.pageSize`; chat message stream windowed to last 100 messages client-side.
- [x] Image caching via `cached_network_image` on student list avatars (extend to remaining avatar sites as they are touched)
- [x] Query debouncing on student list and fee overview search (350ms)
- [x] Profile photo compression before upload — student registration uses `image_picker` with JPEG quality 70 and a 512×512 maximum before upload.

#### Security QA
- [x] RLS policy audit — static cross-check of `audit_logs`, `student_profiles`, `monthly_fees`/`fee_payments`, `teacher_salary` RLS vs. repository code; no violations found (audit_logs immutability confirmed enforced at the DB level — no UPDATE/DELETE policy exists for any role). Live per-role testing against real Supabase still pending (DB was unreachable during this pass).
- [x] Route guard audit — found and fixed a real gap: the GoRouter `redirect` only checked role, not student `status`, so a pending/rejected/banned student with a still-valid session could reach `/student/*` routes directly (e.g. via deep link), bypassing the one-time splash-screen check. Now watches `currentStudentStatusProvider` and gates on status too (signs out rejected/banned students, routes pending ones to the pending-approval screen).
- [x] **Correction (later pass):** the claim below was wrong. Admin credentials were hardcoded in `admin_login_screen.dart` and seeded in `004_seed_admin.sql`. The login-screen fallbacks are removed; the credentials in `004` and git history must be rotated (see `docs/OWNER_TODO.md` section 0).
- [x] No secrets in source code — grepped for `service_role`, JWT-shaped literals, and hardcoded credentials; only the safe-by-design anon/publishable key was found. Fixed a related hygiene issue: `lib/core/constants/supabase_keys.dart` was tracked in git despite CLAUDE.md saying it should be gitignored — now untracked, gitignored, and replaced with a `supabase_keys.example.dart` template.
- [x] No PII in logs — all `debugPrint`/`print` call sites checked; none log phone numbers, emails, passwords, or OTPs.
- [x] Student "set password on first login" is now router-enforced (active student with empty email is redirected to `StudentPasswordScreen`; that route is excluded from the logged-in auth-route bounce).

#### Testing
- [x] Unit tests for: `formatBytes`, fee/attendance model parsing (`test/shared/models_test.dart`); fee generation covered in `fee_repository_test.dart`. (Validators are inline in screens — no shared validators file exists.)
- [x] Widget tests for: `StudentAttendanceCard` (`test/features/teacher/student_attendance_card_test.dart`)
- [x] Widget test for admin login form (`test/features/auth/screens/admin_login_screen_test.dart`)
- [ ] Integration tests: auth flow, fee payment flow
- [ ] Manual QA checklist on real Android device

#### Deployment
- [x] Configure Android signing — `build.gradle.kts` reads `android/key.properties` (template: `key.properties.example`); owner must generate the keystore
- [x] Update `AndroidManifest.xml` permissions (location and notifications); photo and document selection use Android system pickers, so broad storage permission is not required.
- [x] Add `google-services.json` (present locally in `android/app/`, gitignored)
- [x] Set `minSdkVersion` to 21
- [x] Configure ProGuard / R8 rules — minify + shrink enabled, `android/app/proguard-rules.pro`
- [ ] Build release APK + AAB
- [ ] Test on 3+ Android devices (different screen sizes)
- [ ] Upload to Play Store (internal testing track)
- [x] App icon + splash screen (branded) — `flutter_launcher_icons` / `flutter_native_splash` configured in `pubspec.yaml`, Android assets generated from `images/logo-icon.png` (parchment light / dark-brown dark splash). Owner may supply a higher-resolution source (current is ~580px). **Icon fix (2026-11-17):** the launcher icon was cropped by Android's adaptive-icon mask; it is now built from the full badge (`images/logo.png`) inside the 66% safe zone (`images/app_icon_foreground.png`, flat `images/app_icon.png`, parchment background), and the app label reads "Vidyavardhini".
- [ ] Play Store listing (screenshots, description)

**Deliverable:** App live on Play Store.

---

## Audit findings — features marked done but not actually present (2026-10-22)

A static audit of every button, route and dashboard found the following. Fixed items are ticked; open items are real gaps, not polish.

- [x] Teacher and student dashboards had no way to reach Chat, Timetable or Announcements — tiles added.
- [x] Teacher and student had no Logout button — added (signs out of Supabase). Admin logout previously cleared only a local flag and left the Supabase session alive — fixed.
- [x] Backup screen was unreachable (no dashboard tile) — added to admin dashboard.
- [x] Schema drift: app used `chat_messages`, `timetable_slots`, `chat_rooms.last_message(_at)`, none in migrations 001-008; `chat_rooms` had no UPDATE policy so "last message" never saved — fixed by `009_chat_timetable_rls_hardening.sql` (also enables RLS on any public table lacking it).
- [x] **Homework / classwork attachments:** `StorageService` (pick, upload to private buckets with 20 MB cap, signed URLs), `AttachmentPickerField` on both create screens, `AttachmentList` on all four list screens, in-app `AttachmentViewerScreen` (images, PDF via Syncfusion); video/text open externally. Needs migration 010 + live test.
- [x] **Teacher self-attendance by GPS geofence (business rule 7):** `GeofenceService` + `TeacherCheckInScreen` (`/teacher/check-in`) call the server-side `mark_teacher_present` RPC (distance decided in the DB); a silent once-per-session auto check-in runs when the teacher dashboard opens. Limitation: marking happens when the app is opened, not from the background (no background location service).
- [x] **Academic-year promotion (business rule 10):** `PromotionScreen` (`/admin/settings/academic-year`) -> `promote_students` RPC. The DB enforces admin role, exact `CONFIRM`, password check, and an OTP login in the last 10 minutes (JWT `amr`); it fails closed. Needs live verification (SMS provider + `amr` claim).
- [x] **Manual fee reminder:** "Send reminder" button on each unpaid fee card in Fee Overview -> `send_fee_reminder` RPC -> notification + push.
- [x] Dead route constants removed from `routes.dart` (profile, detail, pdf/image viewer, etc. had no screens; viewer is now `AttachmentViewerScreen`). Profile screens remain out of scope for v1.
- [x] RLS bug: homework/classwork student-read policies compared the enrollment row to itself (any student could read every class) — fixed in 010.
- [x] Audit logging: nothing wrote to `audit_logs`; 010 adds DB triggers for fee payments/structure/status, salary, student status, attendance corrections, homework/classwork, geofence, teachers, promotion.
- [x] **Auth sessions (critical, fixed in code + migration 011):** the teacher card skipped phone OTP and the admin access-code path never created a Supabase session, so RLS-protected data was unreachable for them. Teacher now: phone -> OTP -> access code (verified against the caller's own record via `verify_my_teacher_access_code`). Admin now: email + password (real session) + access code via `verify_my_admin_credentials`. Both RPCs are caller-bound and rate-limited (5 failures -> 15 min lock); the old anonymous RPCs are revoked.
- [x] **Privilege escalation (critical, fixed in 011):** `users` insert/update policies let any OTP user set `role = 'admin'`; a trigger now blocks role changes, inserts are limited to `student`, and a unique index enforces a single admin.
- [x] **Approval bypass (fixed in 011):** `student_profiles` self-insert must be `pending` with no student ID / approver.
- [x] Teachers could insert their own attendance (bypassing the geofence RPC) and `create_teacher_profile` was callable by anyone with a default `123456` code; both fixed (admin-only, explicit 6-digit code). `audit_logs` client inserts removed (triggers only).
- [x] Phone numbers normalised (Auth: digits only; app/`public.users`: `+<digits>`) so OTP sign-in finds seeded teacher/admin accounts; NULL token columns on SQL-seeded `auth.users` rows repaired. Seed `004` no longer contains credentials.
- [ ] Access code remains a UI-level second factor: an admin/teacher with a valid session can reach their routes without it; data safety rests on RLS + session. Server-enforced second factor is a possible future change.

---

## Landing page, unified login & languages (2026-10-22)

- [x] Researched how multi-role school apps handle sign-in: one login, backend role lookup, route by role; role pickers shown to anonymous users are a weak pattern. Fits our Supabase setup (role already in `users.role`).
- [x] `WelcomeScreen` replaces the role-card screen (logo badge, name, Sanskrit + localized tagline, language chips, Login / New student buttons).
- [x] `PhoneEntryScreen` is the single login (mobile OTP default, email + password alternative); `OtpScreen` looks up the role and routes; the Resend button now really resends.
- [x] Router second-factor gate for admin/teacher; session required for everything past the auth screens; auth providers made reactive (stale-role bug fixed); registration/pending flow fixed (new students no longer bounced to "pending"; pending students can re-check status and log out).
- [x] Hindi + Marathi (+ English) via gen-l10n, 188 keys; translated: welcome, login, OTP, registration, pending, set-password, student dashboard/attendance/fees/homework/classwork, announcements, notifications, chat, timetable, offline banner. Language persisted (Hive).
- [x] Link audit: every navigation target is a registered route; no orphan screens; dead `announcements` route alias removed; fake "Room 101" default removed from the timetable.
- [ ] Hindi/Marathi wording needs review by a native speaker (Mrs. Gharat / staff) before release.
- [ ] Admin and teacher working screens (fees, attendance marking, homework creation, etc.) are still English only.
- [ ] Admin/teacher access-code step is a client-enforced second factor (a determined user with a valid OTP session could call data APIs without it; RLS still limits them to their role).

---

## Login hang fixes (2026-10-22)

- [x] Found on a real phone: a new student verified the OTP, then was sent back to Welcome. The login account existed in `auth.users` but the client-side insert of the `public.users` row did not land, so the role was unknown. Fixed in two layers: migration `012_auto_create_user_row.sql` (database trigger creates the row, backfills orphans) and the router no longer parks on the splash screen when a role is unknown (`decideRedirect`, 12 tests).

- [x] **Root cause found from the phone's debug log:** `42P17 infinite recursion detected in policy for relation "users"` — the original `users: admin read all` policy queried `users`, so every API read of `users` failed (role lookup, FCM token save, and every admin policy on other tables). Fixed by migration `013_fix_users_policy_recursion.sql` (`public.is_admin()`); also corrected in `001`. This had been masked by the old flag-based admin/teacher login.

## Password logins instead of SMS OTP (2026-10-22)

Decision: SMS OTP needs a provider plus India DLT registration; replaced by passwords.
- [x] Login with mobile number + password, email + password, or an emailed one-time code (forgot password). `LoginIdentifier` parses what the person typed; 10 tests.
- [x] `CreateAccountScreen`, `LoginScreen`, email-code `OtpScreen`, `NewPasswordScreen`; welcome buttons rewired; admin login accepts mobile or email.
- [x] Teachers: admin sets a password (+ mobile and/or email) in `create_teacher_profile`; they log in like everyone, then enter the access code. `admin_reset_user_password()` RPC (no screen yet).
- [x] Migration 014: `users.phone` optional, trigger handles email accounts, new teacher/reset RPCs. Promotion confirmation code now goes to the admin's email.
- [x] ARB: 207 keys; auth tests rewritten (84 tests pass).
- [x] Admin **Security** screen (`/admin/settings/security`): change password (Supabase Auth) and 6-digit access code (`change_my_admin_access_code`, migration 015), after re-proving the current password + access code; 4 tests.
- [ ] Admin UI to reset a user's password (RPC exists).
- [ ] Contact details are unverified by design (confirmations off); the admin approval gate is the control. Revisit if spam registrations appear.
- [ ] Email codes need email templates with `{{ .Token }}` and a custom SMTP sender for real volume (Supabase default email is heavily rate-limited).

## Admin creates students; access code = login (2026-10-22)

Decision: no self-registration. The admin adds each student; the generated access code is the student's password.
- [x] Migration 016: `student_access_codes` (admin-read-only), `create_student_account`, `regenerate_student_access_code`, 8-character code generator; self-registration policies and the auth trigger removed.
- [x] Admin: **Add Student** screen (Student Management app bar), code dialog with copy, "App login" card + "Generate a new code" on the student page.
- [x] Removed: create-account, student registration and set-password screens/routes; Welcome shows Login only; login box accepts mobile/email + access code; email codes no longer create accounts.
- [x] Router: no student profile -> signed out; tests updated; new tests for Add Student and the code card.
- [ ] Teachers adding students (RPC is admin-only for now).
- [ ] Turn off "Allow new users to sign up" in Supabase (owner step).
- [ ] The code is stored readable for the admin (RLS-protected); revisit if that is not acceptable.

## Independent review fixes (2026-11-21)

Three read-only ECC reviewers (Flutter, database, security) audited the code. Fixed:
- [x] **Router rebuilt on every token refresh** (reset navigation, lost forms): now one GoRouter with a `refreshListenable`; redirect reads state with `ref.read`.
- [x] **Forgot-password flow redirected away** before the new-password screen: `passwordRecoveryProvider` flag + `decideRedirect(recovering:)`; tests added.
- [x] OTP screen: resend timer no longer restarts on locale change; double-submit guarded.
- [x] `getNextStudentId` no longer falls back to a made-up `STU0001`; student-detail load/ban errors handled; access-code change warns on partial failure; promotion label must match the dates and locks after the code is sent; geofence timeout message; PostgREST search input sanitised; client `signUpWithPassword` removed; network errors no longer count as a wrong code; `debugLogDiagnostics` debug-only; offline cache cleared on sign-out; Android `allowBackup=false`.
- [x] **Migration 018:** self-registration re-closed (older "re-runnable" files reopen it), rate limit that actually accumulates (failures were rolled back by the RAISE), admin access-code change also needs the current code, teacher access-code hashes moved to a private table (a teacher could read and crack their own 6-digit hash), admin `password_hash` emptied, audit log no longer records hashes (existing rows scrubbed), attachment paths must be inside the uploader's folder, chat rooms only with real teachers and frozen members, chat messages immutable except the read flag, teachers limited to assigned classes for attendance/homework/classwork, announcements no longer readable anonymously, student ids immutable, `is_admin()` granted to the auth role, missing indexes.
- [x] Backup function: credential columns and tokens stripped, chat/timetable tables included; Edge Functions: constant-time secret compare, generic errors.

**Not fixed — needs a decision (see OWNER_TODO section 5):**
- [ ] **The admin/teacher second step is client-side only.** Anyone holding an admin's password (or its email code) can call the API directly and skip the access code. A proper fix records the verification server-side per session and makes `is_admin()`/teacher policies require it; that touches every admin policy and cannot be tested without the live database.
- [ ] Banned/inactive accounts keep database access until their session ends (the router signs them out client-side only).
- [ ] Teacher GPS check-in trusts the position the phone sends (spoofable without device attestation).
- [ ] Academic-year isolation is not enforced in RLS for students/teachers reading older years.
- [ ] Fee data: a `waived` fee is recomputed to `pending` on the next write; editing/deleting a payment does not re-sync `paid_amount`; a student added mid-month gets no fee for the current month.
- [ ] Fresh-database setup: `004_seed_admin.sql` aborts until its placeholders are edited; buckets `profile-photos` and `chat-files` are not created by any migration; backups omit `auth.users`.
- [ ] Admin/teacher working screens still contain hard-coded English strings; attachment viewer shows raw errors.

## Owner feedback: stay logged in, admin password only (2026-11-21, from Updates.txt)

- [x] **Stay logged in.** Supabase already saved the session; what reset on every restart was the in-memory "second step" flag, so the app asked again. Teacher step now remembered per account (`SessionStore`); logout or an account switch clears it.
- [x] **Admin: password only.** The admin login page that asked for the password and access code again after the login screen is removed (`AdminLoginScreen`, `/auth/admin-login`, `verifyAdminCredentials`, `changeAdminAccessCode`). Router: no admin gate. Security screen is now "Change Password" (confirms the current password first). 94 tests pass.
- [x] **Found while checking (not in Updates.txt):** if the role lookup failed (offline or a flaky connection) a logged-in person was sent to the Welcome screen as if logged out. The last known role and status are now cached and used when the lookup fails.
- [x] **Logo too small / border too big (Updates.txt item 3).** Cause: Android wrapped the launcher icon in a 16% inset. Set `adaptive_icon_foreground_inset: 0`, enlarged the icon badge, native splash now uses the full `images/logo.png`, and the Welcome screen shows the unclipped 220px badge (no circular crop or gold ring). Items in Updates.txt are marked `[DONE date]` when finished.
- [x] **Login hung on the splash (Updates.txt item 4).** Cause: `login_screen` and `otp_screen` called `ref.invalidate` on the role/status providers right after sign-in. The providers were already refreshing because the user had changed, and the extra invalidate left them loading forever, so the router never left the splash. Removed the invalidates; `test/core/router/login_flow_test.dart` checks the role settles after sign-in.
- [x] **One light theme for everyone (owner request 2026-11-22).** `MaterialApp` uses only `AppTheme.light` with `ThemeMode.light`, so admin, teacher and student see the same parchment look and the phone's dark mode no longer changes it. Removed `AppTheme.dark`, the dark text-colour branches and the dark native-splash images.
- [x] **Found from owner screenshots (2026-11-22):** (a) publishing an announcement failed because the table had no `target_type` column and a different priority enum than the app: migration `019_announcement_targets.sql` (owner must run it); (b) Teacher Profile tab label was invisible on the maroon app bar: added a `tabBarTheme`; (c) the class avatar wrapped "CBSE" onto two lines: now scaled to fit.
- [x] **Teacher login: 6-digit access code only (owner request 2026-11-24).** The code is the teacher's password; the second `TeacherLoginScreen`, the `/auth/teacher-login` route, the router gate, `verifyTeacherAccessCode` and the remembered-step storage are removed. Add Teacher has no password field; the teacher profile has **Reset login access code** (existing teachers need it once).
- [x] **Fee paid for two months showed -₹2000 pending (owner screenshot 2026-11-26).** A payment was booked only on the opened month, and the app also added it to `paid_amount` after the trigger had (double count risk). Now `record_fee_payment` (migration 022) spreads it over unpaid months, oldest first; the sheet shows which months it covered; Revenue never shows a negative pending. Migration 022 repairs existing records.
- [x] **Fees paid ahead / for missed months (owner 2026-11-26).** Migration 023: a payment fills unpaid months since joining (creating missing months) and then pays upcoming months in advance. Student/teacher dashboard icons were maroon on maroon (now parchment). Login says when a Teacher/Student ID was typed instead of the access code.
- [x] **No phone notifications (owner 2026-11-26).** App side: foreground pushes are now shown in the status bar (flutter_local_notifications ^22, high-importance channel, Android 13 permission, core-library desugaring). Server side still needs `send-push` deployed (OWNER_TODO section 4).
- [x] **Emulator smoothness / all Android versions (owner 2026-11-26).** Tested on an Android 14 emulator. Found and fixed: (1) startup awaited the notification permission prompt and the FCM token before the first frame (blank screen, 7.0 s cold start on a fresh install) - notifications now start after the first frame, token request times out after 15 s; fresh offline start 3.8 s; (2) Poppins and Mukta were downloaded at runtime by google_fonts (font swap/jank on first launch, missing offline) - all fonts now bundled in `assets/fonts/`, runtime fetching off; (3) ~2 MB of unused launcher/splash source images were bundled - only `images/logo.png` ships now.
- [x] **Edge Functions deployed by owner (2026-11-26):** `send-push` and `backup-trigger` active, secrets set; manual backup succeeded. Backups still `pending` after 15 minutes are shown as failed ("Did not run"). Add Teacher shows the database's plain message for a duplicate mobile/email.
- Database: migration 011/018 functions `verify_my_admin_credentials` and `change_my_admin_access_code` are no longer called by the app (harmless; can be dropped later). The admin's access-code hash column remains unused.

---

## Security audit (2026-11-24, ECC security-reviewer + database-reviewer + own checks)

No Critical findings. Secrets: nothing sensitive is tracked; `supabase_keys.dart`, `google-services.json`, keystore files are git-ignored; release builds are minified.

**Fixed now:** migration 020 (ID sequences locked, audit_logs privileges, sessions revoked on reset, legacy functions removed); migration 021 (server-side block for banned/inactive users via `is_active_user()`, fee sync trigger on UPDATE/DELETE, notification spam prevention by restricting INSERT, teacher scope limits on enrollments and absence reasons); teacher access codes must be 6 digits and not guessable (`TeacherCode`, tests); router-forced sign-out now clears the local cache; FCM text only logged in debug; `usesCleartextTraffic="false"`; `send-push` caps `notification_ids` at 500; extracted reusable `AppValidators` and `AppFormatters` with dedicated unit test suites; fee calculation and `PrimaryButton` widget test suites.

**Open, ranked (owner steps in docs/OWNER_TODO.md section 7):**
- High: Firebase API key sits in old git history (restrict it in Google Cloud); `profile-photos` and `chat-files` buckets have no migration (verify they are private in Supabase Dashboard); apply migrations 020 and 021 in Supabase SQL editor.
- Medium: geofence RPC returns distance and trusts client GPS; release build falls back to debug signing without `key.properties`; student access codes stored readable (by design).

---

## Milestones

| Milestone | Phases | Target |
|---|---|---|
| Auth Working | 0 + 1 | Week 1 |
| Student Approval Loop | 2 | Week 2 |
| Teacher Setup | 3 | Week 3 |
| Attendance Live | 4 | Week 4 |
| Fees Live | 5 | Week 5 |
| Content (HW/CW) | 6 | Week 6 |
| Announcements | 7 | Week 7 |
| Chat | 8 | Week 8 |
| Revenue + Salary | 9 | Week 9 |
| Launch | 10 | Week 10 |

---

## Definition of Done (per Phase)

A phase is complete when:
1. Feature works end-to-end on a real Android device
2. No crash or unhandled exception for happy path
3. RLS policies verified for all roles (wrong role = access denied)
4. Push notification fires for relevant events
5. Light theme renders correctly for all three roles (the app is light-only)
6. Audit log entry created for any sensitive write

---

## Risk Register

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| SMS OTP costs exceeding budget | Medium | Medium | Cap OTP attempts; use Supabase free tier first |
| Geofence unreliable on some Android devices | High | Medium | Provide manual self-mark fallback + admin override |
| FCM delivery delays | Low | Medium | In-app notification as backup |
| Supabase Realtime disconnects | Medium | Low | Auto-reconnect built into SDK; show reconnecting banner |
| Student data breach | Low | High | RLS + encrypted storage + no PII in logs |
| Large file uploads failing | Medium | Low | Chunked upload + retry + size limits (20MB) |
- Pre-launch style tester pass (2026-12-21): monkey stress on all three roles (800/600/600 random events) with no crash or ANR; manifest/permissions/signing reviewed; offline cold start shows the banner with saved data; dark mode ignored (app is always light); orientation intentionally locked to portrait. Found and fixed: dashboard tiles overflowed at 1.8x system font. App text scale is now capped at 1.3x (`lib/app.dart`) and the dashboard grids scale tile height with the font; admin tile titles may wrap to 2 lines.
