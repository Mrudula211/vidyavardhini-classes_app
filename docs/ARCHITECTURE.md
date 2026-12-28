# ARCHITECTURE.md — Vidyavardhini Classes

## 1. System Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                        Flutter App                              │
│  ┌──────────┐  ┌──────────────┐  ┌──────────────────────────┐  │
│  │  Admin   │  │   Teacher    │  │        Student           │  │
│  │  Shell   │  │    Shell     │  │         Shell            │  │
│  └────┬─────┘  └──────┬───────┘  └───────────┬──────────────┘  │
│       │               │                       │                 │
│  ┌────▼───────────────▼───────────────────────▼──────────────┐  │
│  │              Riverpod State Layer                          │  │
│  │   Providers → AsyncNotifiers → Repositories              │  │
│  └────────────────────────┬──────────────────────────────────┘  │
│                           │                                     │
│  ┌────────────────────────▼──────────────────────────────────┐  │
│  │                   Service Layer                            │  │
│  │  SupabaseService  StorageService  NotificationService     │  │
│  │  GeofenceService  BackupService   CacheService (Hive)     │  │
│  └────────────────────────┬──────────────────────────────────┘  │
└───────────────────────────┼─────────────────────────────────────┘
                            │ HTTPS / WSS
          ┌─────────────────┼──────────────────────────┐
          │                 │      Supabase Backend     │
          │  ┌──────────────▼──────────┐               │
          │  │   PostgreSQL Database   │               │
          │  │   + Row Level Security  │               │
          │  └──────────────┬──────────┘               │
          │                 │                           │
          │  ┌──────────────▼──────────┐               │
          │  │    Supabase Auth        │               │
          │  │    (Phone OTP via SMS)  │               │
          │  └─────────────────────────┘               │
          │                                            │
          │  ┌──────────────────────────┐              │
          │  │    Supabase Storage      │              │
          │  │    Buckets:              │              │
          │  │    - profile-photos      │              │
          │  │    - homework-files      │              │
          │  │    - classwork-files     │              │
          │  │    - chat-files          │              │
          │  └──────────────────────────┘              │
          │                                            │
          │  ┌──────────────────────────┐              │
          │  │    Supabase Realtime     │              │
          │  │    - messages table      │              │
          │  │    - notifications table │              │
          │  └──────────────────────────┘              │
          │                                            │
          │  ┌──────────────────────────┐              │
          │  │    Edge Functions        │              │
          │  │    - monthly-fee-gen     │              │
          │  │    - fee-reminder        │              │
          │  │    - backup-trigger      │              │
          │  │    - fcm-push-send       │              │
          │  └──────────────────────────┘              │
          └────────────────────────────────────────────┘
                            │
          ┌─────────────────▼──────────────────────────┐
          │           Firebase (FCM)                    │
          │   Push notifications → Android / iOS       │
          └─────────────────────────────────────────────┘
```

---

## 2. Flutter App Architecture

### 2.1 Layer Responsibilities

```
Screen (Widget)
  ↓ watches/reads
Provider (Riverpod AsyncNotifier)
  ↓ calls
Repository (interface + Supabase implementation)
  ↓ calls
Service (SupabaseService, StorageService, etc.)
  ↓ calls
Supabase SDK / Platform APIs
```

### 2.2 Feature Module Structure

Each feature folder follows this pattern:

```
features/admin/students/
├── screens/
│   ├── student_list_screen.dart
│   ├── student_detail_screen.dart
│   └── student_approval_screen.dart
├── widgets/
│   ├── student_card.dart
│   └── approval_dialog.dart
├── providers/
│   ├── student_list_provider.dart        # @riverpod AsyncNotifier
│   └── student_approval_provider.dart
└── repository/
    ├── i_student_repository.dart         # Abstract interface
    └── supabase_student_repository.dart  # Concrete implementation
```

### 2.3 Navigation (go_router)

```
/                           → SplashScreen
/role-select                → WelcomeScreen (landing; replaced the role-card screen)
/auth/phone                 → PhoneEntryScreen
/auth/otp                   → OTPScreen
/auth/admin-code            → AdminCodeScreen
/auth/teacher-code          → TeacherCodeScreen
/auth/student-register      → StudentRegistrationScreen
/auth/pending               → PendingApprovalScreen

/admin/**                   → AdminShell (BottomNav)
/teacher/**                 → TeacherShell (BottomNav)
/student/**                 → StudentShell (BottomNav)
```

Shell widgets wrap feature screens with role-appropriate navigation bars.

---

## 3. Authentication Flow

```
          ┌──────────────────────────────────────────────────────────┐
          │                    Supabase Auth                         │
          │                                                          │
          │  verifyOtp(phone, otp)                                   │
          │  → returns Session { access_token, user.id }             │
          │  → JWT contains custom claim: role = 'admin|teacher|...' │
          └──────────────────────────────────────────────────────────┘
                              ↑
          Phone → OTP → Supabase OTP verification
                              ↓
          [Admin]  → check access_code hash → check password hash
          [Teacher]→ the 6-digit access code is the password (no second step)
          [Student]→ check pending/active status
                              ↓
          Store Session in Hive (encrypted) for auto-login
                              ↓
          GoRouter redirect logic reads authStateProvider
          → routes to correct shell
          → student: also gates on status (pending / rejected / banned)
            and forces StudentPasswordScreen when email is unset
```

Role is stored in the `users` table and embedded in JWT via a Supabase Auth hook (PostgreSQL function).

### 3.1 Unified login (as built)

There is no role picker and **no SMS**. `WelcomeScreen` -> `LoginScreen`: mobile number or email (`LoginIdentifier.parse` decides which) + password. For students the password is their **access code**. "Forgot password?" emails a one-time code (`OtpScreen`) and then offers `NewPasswordScreen`. After sign-in the app reads `users.role` and `roleDestination()` decides the next step.

**Accounts are created by the admin only** (no self-registration; turn off "Allow new users to sign up" in Supabase):
- Student: `create_student_account` (admin RPC) creates the login (phone and/or email, password = a generated 8-character access code), the `users` row, the active `student_profiles` row with the next STU id, the enrolment for the current year, the fee structure, and a readable copy of the code in `student_access_codes` (admin-read-only RLS) so the admin can show/share it. `regenerate_student_access_code` replaces a lost code.
- Teacher: `create_teacher_profile` (the app sends the 6-digit access code as the password; the old hash row in `private.teacher_access_codes` is no longer used) and `admin_reset_user_password` to give a new code. Admin: seeded; logs in with the password only and changes it on the Security screen.
- `admin_reset_user_password` for any forgotten password.

**Trade-off:** the access code is stored readable for the admin (so it can be shown again) — it is protected by RLS, but it is not hashed-only like a normal password. Codes are 8 characters from a 31-symbol alphabet (about 40 bits), regenerated on request.

**Staying logged in:** Supabase persists the session on the device, so people stay logged in across restarts until they log out. The app also remembers (`SessionStore`, Hive box `settings`) the last known role/status, so a restart or a patchy connection never makes a logged-in person look logged out. Logout clears all of it.

**Teachers:** their 6-digit access code is the password, so there is no app-only second step to bypass (this closes the earlier limitation). Trade-off: a 6-digit code has 1,000,000 combinations, so it relies on Supabase's sign-in rate limits; the admin can reset it any time from the teacher's profile.

The router is built once (`refreshListenable`), never rebuilt on provider changes.

`appRouterProvider.redirect` is the single gate (pure function `decideRedirect`): no session -> auth screens only; session without a known role -> Welcome (never the splash); students: no profile / rejected / banned -> signed out, pending (legacy) -> waiting screen, active -> app; **admin and teacher must pass their access-code step** (`adminAuthenticatedProvider` / `teacherAuthenticatedProvider`, cleared on logout or account switch) before reaching any other screen; role-prefixed routes are role-checked; `/auth/new-password` is allowed for any signed-in role. `currentUserIdProvider` makes the user/role/status providers react to login and logout.

### 3.2 Localization

Flutter `gen-l10n`: `lib/l10n/app_{en,hi,mr}.arb` -> generated `AppLocalizations`; use `context.l10n.<key>` (`lib/l10n/l10n_context.dart`). The chosen language is stored in Hive box `settings` (`localeProvider`); `LanguageSwitcher` is on the welcome, login and registration screens. Parent/student-facing screens are translated; admin and teacher working screens remain English (staff sign-in verification screens are translated). Dates and month names use the active locale. Add a string by adding it to the ARB files (`test/l10n/arb_completeness_test.dart` fails if hi/mr drift from en).

`NotificationService` registers FCM, saves `users.fcm_token` (including on auth state change), and exposes foreground/background handlers. Dashboards use `NotificationBellButton` with an unread badge backed by `unreadNotificationCountProvider`.

### Offline & cache

- `CacheService` (Hive box `app_cache`) stores JSON list payloads with TTL.
- Read repositories for announcements, homework, student attendance (month), and student fees use `fetchWithCacheFallback` so a failed network call returns last-good cache when available.
- Teacher names for students: repositories embed `teacher_profiles:teacher_directory(full_name)` (name-only mirror table, migration 025) instead of `teacher_profiles`, which students cannot read. The chat teacher picker reads `teacherDirectoryProvider`.
- `connectivityStatusProvider` / `isOnlineProvider` drive a global `OfflineBanner`; write screens call `guardOnline()` before mutating (every admin/teacher mutation does). User-facing error text goes through `friendlyError()` (`lib/core/utils/friendly_error.dart`), which turns network failures into a plain message and never shows raw exceptions.

---

## 4. Database Architecture

### 4.1 Schema Groups

| Group | Tables |
|---|---|
| Auth & Users | `users`, `admin_profiles`, `teacher_profiles`, `student_profiles` |
| Academic | `academic_years`, `student_enrollments`, `teacher_assignments` |
| Attendance | `student_attendance`, `absence_reasons`, `teacher_attendance` |
| Content | `homework`, `homework_attachments`, `classwork`, `classwork_attachments` |
| Communication | `chat_rooms`, `messages`, `announcements`, `announcement_attachments`, `announcement_seen` |
| Finance | `fee_structure`, `monthly_fees`, `fee_payments`, `teacher_salary` |
| System | `notifications`, `audit_logs`, `geofence_settings`, `backup_logs`, `promotion_history` |
| Schedule | `teacher_timetable` |

### 4.2 Key Relationships

```
users (1) ──────────── (1) admin_profiles
users (1) ──────────── (1) teacher_profiles
users (1) ──────────── (1) student_profiles

student_profiles (M) ── (1) academic_years  [via student_enrollments]
teacher_profiles (M) ── (1) academic_years  [via teacher_assignments: one row per whole class (board + standard), migration 031]

student_profiles (1) ── (M) student_attendance
student_profiles (1) ── (M) monthly_fees
student_profiles (1) ── (M) fee_payments [via monthly_fees]

teacher_profiles (1) ── (M) teacher_attendance
teacher_profiles (1) ── (M) teacher_salary

teacher_profiles (1) ── (M) homework
teacher_profiles (1) ── (M) classwork

student_profiles (M) ── (M) teacher_profiles  [via chat_rooms]
chat_rooms (1) ────────── (M) messages
```

### 4.3 RLS Policy Strategy

**users table:**
- Anyone can insert their own record (registration)
- Users can read their own record
- Admin can read/update all records

**student_profiles:**
- Student can read own row only (`auth.uid() = id`)
- Teacher can read students in assigned classes
- Admin can read/write all rows

**monthly_fees:**
- Student can read own rows only
- Admin can read/write all
- Teacher: no access

**messages:**
- Sender or receiver can read
- Anyone authenticated can insert (to rooms they're a member of)
- Admin can read all rooms

**audit_logs:**
- Insert only (no update, no delete)
- Admin can read all
- No other role can read

---

## 5. State Management Detail

### 5.1 Auth State

```dart
// Global auth state — watched by GoRouter redirect
@riverpod
Stream<AuthState> authState(AuthStateRef ref) {
  return Supabase.instance.client.auth.onAuthStateChange;
}

// Current user profile (derived from auth state)
@riverpod
Future<AppUser?> currentUser(CurrentUserRef ref) async { ... }
```

### 5.2 Data Fetching Pattern

```dart
@riverpod
class StudentList extends _$StudentList {
  @override
  Future<List<StudentProfile>> build() async {
    return ref.read(studentRepositoryProvider).getStudents();
  }

  Future<void> approveStudent(String studentId, String assignedId) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref.read(studentRepositoryProvider).approve(studentId, assignedId);
      return ref.read(studentRepositoryProvider).getStudents();
    });
  }
}
```

### 5.3 Realtime Chat

```dart
// Subscribes to Supabase Realtime channel for a chat room
@riverpod
Stream<List<Message>> chatMessages(ChatMessagesRef ref, String roomId) {
  final client = Supabase.instance.client;
  return client
    .from('messages')
    .stream(primaryKey: ['id'])
    .eq('room_id', roomId)
    .order('created_at')
    .map((data) => data.map(Message.fromJson).toList());
}
```

---

## 6. Storage Architecture

### 6.1 Bucket Structure

```
profile-photos/          (private)
  {user_id}/avatar.jpg

homework-attachments/    (private — accessible to enrolled students)
  {homework_id}/{filename}

classwork-attachments/   (private — accessible to enrolled students)
  {classwork_id}/{filename}

chat-files/              (private — accessible to room members only)
  {room_id}/{message_id}/{filename}
```

### 6.1b Attachment storage (implemented)

Private buckets `homework-attachments` and `classwork-attachments` (20 MB limit). Object path `<teacher_uid>/<timestamp>_<filename>`; `*_attachments.file_url` stores that path (not a URL). Teachers may upload only into their own folder; reads are allowed when the caller can read the matching attachment row (teacher owner, admin, students of the class). The app views files through 1-hour signed URLs (`StorageService.signedUrl`).

**Homework submissions (migration 030).** Private bucket `homework-submissions`, path `<student_uid>/<timestamp>_<filename>`. Flow: student picks photos (camera via `image_picker`) or files → `ContentRepository.submitHomework` uploads them, inserts `homework_submissions` (the database trigger sets `submitted_at` and `is_late`), then `homework_submission_files`; any failure removes the uploads and the half-written row. The row's existence is "done" — no teacher step. Teachers see per-homework "Submitted x / y" (`teacherSubmissionCountsProvider`, two queries for the whole list) on the homework list and the dashboard's "Homework submissions" panel, and a per-student Done / Not submitted / Late list (`homeworkSubmissionStatusProvider`). Reminders are pure-SQL cron jobs (section 12).

### 6.2 Upload Flow

```
User selects file (file_picker)
  → validate size (max 20MB) and type
  → upload to Supabase Storage (streaming)
  → get signed URL or public URL
  → save URL to DB record (homework_attachments, etc.)
```

---

## 7. Push Notification Architecture

```
Event occurs (e.g., homework uploaded)
  → Supabase DB trigger fires
  → calls Edge Function: fcm-push-send
  → Edge Function fetches target users' FCM tokens from users table
  → sends FCM batch request to Firebase
  → Firebase delivers to devices
  → Flutter app: firebase_messaging.onMessage handler
  → creates in-app notification record
  → shows snackbar or local notification
```

### 7.1 Automatic Monthly Fee Reminder

Supabase pg_cron job (scheduled via Edge Function or Supabase cron):

```sql
-- Runs at 9:00 AM on the 10th of every month
SELECT cron.schedule(
  'monthly-fee-reminder',
  '0 9 10 * *',
  $$SELECT net.http_post(url := 'https://.../fee-reminder')$$
);
```

---

## 8. Geofencing Architecture

**As built:** the phone only supplies a GPS position. `mark_teacher_present(lat, lng)` (SECURITY DEFINER) computes the haversine distance to `geofence_settings` and records `teacher_attendance` itself, never overwriting leave/holiday/manual corrections. Triggers: the check-in screen (button + auto on open) and a silent once-per-session attempt when the teacher dashboard opens. Background (app closed) auto-marking is not implemented. The original sketch follows.


```
Teacher opens app or app is in background
  → GeofenceService.startMonitoring()
  → geolocator.getPositionStream()
  → calculate distance from centre point
  → if distance ≤ radius AND not already marked today:
      → call attendanceRepository.markTeacherPresent(lat, lng, timestamp)
      → stop monitoring for today
```

Settings stored in `geofence_settings` table (admin configures via settings screen).

---

## 9. Offline Strategy

| Data Type | Cached? | Cache Duration |
|---|---|---|
| Student profile (own) | Yes (Hive) | Until app restart |
| Announcements list | Yes (Hive) | 1 hour |
| Homework list | Yes (Hive) | 30 minutes |
| Attendance history | Yes (Hive) | 1 hour |
| Fee records (own) | Yes (Hive) | 30 minutes |
| Chat messages | No | — |
| Revenue data | No | — |
| Admin lists | No | — |

Write operations require an internet connection. Display a banner when offline.

---

## 10. Security Architecture

### 10.1 Layers

1. **Transport:** HTTPS for all API calls, WSS for Realtime
2. **Auth:** Supabase JWT (RS256), refreshed automatically
3. **DB:** RLS policies enforce role-based access per row
4. **App:** Role-based route guards in go_router
5. **UI:** Role-based widget visibility (teachers never see fee edit buttons)

### 10.2 Sensitive Data

| Data | Storage Location | Notes |
|---|---|---|
| Auth tokens | Supabase Flutter SDK (secure storage) | Auto-managed |
| Access codes | Supabase DB (bcrypt hashed) | Never sent in plaintext |
| Phone numbers | Supabase Auth + profiles | Encrypted at rest |
| Profile photos | Private Supabase Storage bucket | Signed URLs with expiry |
| FCM tokens | `users.fcm_token` column | Refreshed by app |

### 10.3 Audit Trail

Every write to sensitive tables (fees, salary, attendance corrections, student status changes) calls `insert_audit_log(action, entity_type, entity_id, old_val, new_val)` — either via DB trigger or application code.

---

## 11. Academic Year Isolation

All major tables include `academic_year_id`. Queries always filter by the current academic year (stored in `academic_years.is_current = true`).

```dart
// academicYearProvider — fetched once at app start
@riverpod
Future<AcademicYear> currentAcademicYear(Ref ref) async {
  return supabase.from('academic_years').select().eq('is_current', true).single();
}
```

Historical data queries (admin only) accept an `academicYearId` parameter. Student and teacher data providers always inject `currentAcademicYear.id`.

---

## 12. Edge Functions

| Function | Trigger | Purpose |
|---|---|---|
| `send-push` | `notifications` INSERT trigger → pg_net | Send FCM (HTTP v1) push; stamps `sent_at`; clears dead `fcm_token`s |
| `backup-trigger` | `backup_logs` INSERT (pending) trigger → pg_net | Dump all tables to JSON in private `backups` bucket; 30-day retention |

Implemented in `supabase/functions/` and wired by `supabase/migrations/008_automation.sql`.
Edge Functions are deployed with `--no-verify-jwt` and authenticate callers with the
`x-automation-secret` header (Vault secret `automation_secret` ↔ function secret `AUTOMATION_SECRET`).

Pure-SQL pg_cron jobs (UTC; IST = UTC+5:30):

| Job | Schedule | Action |
|---|---|---|
| `monthly-fee-generate` | `1 0 1 * *` | `generate_monthly_fees_for_month(month, year)` |
| `monthly-fee-reminder` | `30 3 10 * *` (09:00 IST) | `queue_fee_reminders()` inserts notifications → push trigger |
| `daily-backup` | `30 20 * * *` (02:00 IST) | inserts pending `backup_logs` row → backup trigger |
| `homework-due-today` | `30 11 * * *` (17:00 IST) | `queue_homework_reminders('due_today')`: students who have not uploaded homework due today |
| `homework-overdue` | `30 3 * * *` (09:00 IST) | `queue_homework_reminders('overdue')`: students who did not upload homework due yesterday |

---

## 13. Scalability Notes

- 140 students × 12 months × 10 years = 16,800 monthly_fee rows — trivial for PostgreSQL
- Attendance: 140 students × 300 days × 10 years = 420,000 rows — well within range
- Messages: partitioned by `room_id`; archive old rooms after academic year end
- All list queries paginated (page size: 25–50)
- Indexes on: `student_id`, `academic_year_id`, `date`, `status`, `board+standard`

**Push display:** FCM messages that arrive while the app is open are shown in the status bar by `flutter_local_notifications` (`NotificationService`); all pushes use the high-importance Android channel `vidyavardhini_default` (set in AndroidManifest and in `send-push`). Delivery itself needs the `send-push` Edge Function deployed (docs/OWNER_TODO.md section 4).

**Startup and fonts:** `main()` draws the first frame before setting up notifications (`NotificationService.initialize()` runs in a post-frame callback; the FCM token request times out after 15 s). All fonts (Cinzel, Poppins, Mukta) are bundled in `assets/fonts/` and `GoogleFonts.config.allowRuntimeFetching = false`, so nothing is downloaded at runtime.
