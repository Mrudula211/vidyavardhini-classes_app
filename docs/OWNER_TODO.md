# OWNER_TODO.md — Steps only you can do

Everything that can be built without your accounts, devices or secrets is done.
This file is the single, current list of what is left for you. (Older steps about
SMS providers, DLT registration, test phone numbers and parent self-registration
no longer apply and were removed: the app has **no SMS**, and **the admin creates
every student**.)

Updated 2026-12-21.

---

## 7. Security follow-ups (from the 2026-11-24 audit)

You need to do the following manually:

1. [x] (done, owner-confirmed 2026-12-11; banned-student test not separately confirmed) **Run migrations 020, 021, 022 and 023 in that order** (`020_security_hardening_2.sql`, `021_security_hardening_3.sql`, `022_fee_payment_allocation.sql`, `023_fee_advance_and_backfill.sql` in `supabase/migrations/`) in the Supabase SQL Editor, after 019. Migration 021 enforces server-side blocks for banned/inactive users, fixes the fee sync trigger for UPDATE/DELETE, blocks notification self-insert spam, and scopes teacher reads on enrollments and absence reasons. Afterwards test once with a banned test student: they must see no data.
2. [x] (done, owner-confirmed 2026-12-11) **Restrict the Firebase API key:** Google Cloud Console -> APIs & Services -> Credentials -> open the Android key of your Firebase project -> Application restrictions: Android apps -> add package `com.vidyavardhini.classes` and your app's SHA-1 -> Save. (The key is in old git history, so restricting it matters while the repo is not private.)
3. [x] (checked 2026-12-11: `profile-photos` and `chat-files` do not exist yet, nothing is public; create any future bucket as Private) **Check the storage buckets:** Supabase -> Storage -> `profile-photos` and `chat-files` -> make sure each shows **Private**. If either is Public, edit it and turn Public off.
4. [x] (done 2026-12-11: sign-in limit set to 10 requests per 5 min per IP; CAPTCHA intentionally left off because the app has no CAPTCHA screen) **Tighten sign-in limits:** Supabase -> Authentication -> Rate Limits -> lower the sign-in attempts per hour; Authentication -> Attack Protection -> CAPTCHA is NOT needed. Teachers log in with a 6-digit code, so this matters.
5. [x] (keystore created 2026-12-11 at `C:\Users\asusm\keys\vidyavardhini-upload.jks`, `android/key.properties` filled in, release SHA-1 added to the Firebase API key; keep a backup of the `.jks` and its password, losing it blocks Play Store updates) **Before the Play Store:** create the release keystore and `android/key.properties` (see `android/key.properties.example`). Without it the release build is signed with the debug key.

---

## 1. Where things stand

**Confirmed working on your phone**
- [x] Admin login and the admin dashboard (now password only, no access code).
- [x] Admin credentials replaced (the exposed ones are no longer valid).
- [x] Student approval, student ID, student dashboard login, dark-mode text, Hindi/Marathi chips.
- [x] Migrations up to 014 applied (RLS safety net, hardening, recursion fix, password logins).
- [x] **Test data removed (2026-12-22).** Every test student, teacher and their data (attendance, homework, classwork, chats, fees, salaries, announcements, storage files, old backups) was deleted; only the admin, academic years and geofence remain. Accounts named in the audit log were retired (login blocked, mobile/email freed) because audit logs are permanent. The next student ID is STU0017. The one-time script is kept outside the repo, in Documents\vidyavardhini-reset.

**Written and tested in code, but not yet confirmed against your live database**
- [x] Migrations **013 to 019** confirmed applied on the live database (SQL checks all returned `true`, owner-confirmed 2026-12-21): 013 is_admin, 014 reset, 015 security, 016 students + codes, 017 logins, 018 `private.teacher_access_codes`, 019 `announcements.target_type`.
- [ ] Add Student screen, access-code card, "Generate a new code".
- [ ] Attachments, teacher GPS check-in, promotion, fee reminders, audit logs.
- [ ] Push notifications, monthly fee generation, fee reminders and nightly backups (need section 4).

---

## 2. Do this next (about 15 minutes)

0g. [ ] **Run migration 031** (`supabase/migrations/031_class_assignments_and_teacher_timetable.sql`): Supabase > SQL Editor > New query > paste the whole file > Run (accept the popup). It changes class assignment to a whole class (board + standard, all subjects) for the year, lets a teacher post homework/classwork in any subject of their classes, and lets assigned teachers edit their classes' weekly timetable. Existing per-subject assignments are merged into one per class. **Run it before installing the app build with the new "Assign a Class" dialog**: until then saving an assignment fails, and homework in a subject other than an old assigned one is refused. Tell me when done and I will re-test.
0f. [x] (applied 2026-12-23; reminder cron jobs scheduled) **Run migration 030** (`supabase/migrations/030_homework_submissions.sql`): Supabase > SQL Editor > New query > paste the whole file > Run (accept the popup). It adds student homework uploads: the `homework_submissions` tables, the private `homework-submissions` file bucket, the automatic "Late" flag, and two daily reminder jobs (17:00 IST "due today", 09:00 IST "overdue") for students who have not uploaded. **Run it before installing the app build that has "Upload homework"**: until then students see an error when they try to upload, and the teacher's "Submitted x / y" stays empty. Tell me when done and I will re-test.
0e. [x] (applied 2026-12-22; check query returned both policies and both functions; live re-test of a teacher correcting today's attendance still pending) **Run migration 029** (`supabase/migrations/029_teacher_correct_today_attendance.sql`): Supabase > SQL Editor > New query > paste the whole file > Run (accept the popup). It lets a teacher correct **today's** attendance for their own classes (re-submitting Mark Attendance currently fails with a permission error). Older days stay admin-only. Until it is run, the app now shows "You are not allowed to make this change. If it needs correcting, ask the admin." instead of the raw database error. Tell me when done and I will re-test.
0d. [x] (done and verified 2026-12-21: the teacher sees the student name; a teacher reads only students they chat with) **Run migration 028** (`supabase/migrations/028_student_directory.sql`): Supabase > SQL Editor > New query > paste the whole file > Run (accept the popup). Without it a teacher who is not assigned to a student's class sees "Student" instead of the student's name in the doubt chat (the app still works). Tell me when done and I will re-test.
0c. [x] (done and verified 2026-12-21: unassigned subject blocked for homework and classwork, audit rows appear) **Run migration 027** (`supabase/migrations/027_subject_check_and_more_audit.sql`): Supabase > SQL Editor > New query > paste the whole file > Run (accept the 'potential issues' popup). It makes the database refuse homework/classwork for a subject the teacher is not assigned, and adds audit-log entries for attendance, timetable, announcements and class assignments. The app build already offers only assigned subjects, so it works before and after this step. After running, tell me and I will re-test.
0b. [x] (done and verified 2026-12-21 on three emulators: student starts a chat, teacher replies, both see messages live) **Run migration 026** (`supabase/migrations/026_chat_room_create_fix.sql`) the same way: SQL Editor > New query > paste > Run. Without it a student's Ask a doubt > Choose a teacher closes with an error.
0. [x] (done 2026-12-21; student timetable shows the teacher name, Ask a doubt lists teachers) **Run migration 025** (teacher names for students): open Supabase > SQL Editor > New query, paste the whole of `supabase/migrations/025_teacher_directory.sql`, click Run. It should say Success. Then install the next build and check a student can open Ask a doubt > Choose a teacher and sees the teacher's name on the timetable. **Install the app update only after this**, otherwise student homework, classwork, timetable and chat screens fail to load.

1. [x] (done 2026-12-21: all checks below returned `true` for 013-019; 020-023 were confirmed in section 7) **Check which migrations are applied.** In the Supabase SQL Editor run this. Every column should say `true`:
   ```sql
   select
     exists (select 1 from pg_proc where proname = 'is_admin')                       as m013_is_admin,
     exists (select 1 from pg_proc where proname = 'admin_reset_user_password')      as m014_reset,
     exists (select 1 from pg_proc where proname = 'change_my_admin_access_code')    as m015_security,
     exists (select 1 from pg_proc where proname = 'create_student_account')         as m016_students,
     exists (select 1 from pg_tables where tablename = 'student_access_codes')       as m016_codes,
     exists (select 1 from pg_proc where proname = 'get_student_login_methods')      as m017_logins;
   ```
   Also check **018** (run it last; it re-closes self-registration):
   ```sql
   select exists (select 1 from pg_tables where schemaname = 'private' and tablename = 'teacher_access_codes') as m018_applied;
   ```
   And **019** (announcements; without it publishing an announcement fails with "Could not find the 'target_type' column"):
   ```sql
   select exists (select 1 from information_schema.columns where table_name = 'announcements' and column_name = 'target_type') as m019_applied;
   ```
2. [x] (nothing missing, 2026-12-21) **Run any missing migration**, in numeric order, from `supabase/migrations/` (paste the whole file, click Run, accept the "potential issues" popup — it only replaces functions and old policies). Each file is safe to re-run.
3. **Authentication -> Sign In / Providers:**
   - turn **OFF "Allow new users to sign up"** (nobody should be able to create an account on their own);
   - keep the **Email** and **Phone** providers enabled with **"Confirm email"** and **"Enable phone confirmations"** off. The Twilio placeholder values stay — nothing is ever sent.
4. **Make the GitHub repository private** (Settings -> General -> Danger zone -> Change visibility). The old admin password is still in its history.
5. **Install the newest build:** plug in the phone, run `flutter install -d <your phone id> --release` (find the id with `flutter devices`), or copy `build\app\outputs\flutter-apk\app-release.apk` to the phone.

---

## 3. Test on the phone, in this order

Use made-up names and numbers. Tell me what happens, with a screenshot of anything wrong.

**Emulator run 2026-12-21 (release build, Android emulator `vidya_test`, live Supabase):**
- [x] 1 Admin login + session kept after full close and reopen. Passed.
- [x] 2 Add a student (STU0003, access code shown). Passed.
- [x] 3 Student login; Homework, Classwork, Fee status, Timetable show empty messages. Passed.
- [x] 4 New access code works, old one rejected (checked against the Supabase login endpoint). Passed.
- [x] 5 Hindi and Marathi on the login screen; the student dashboard follows Hindi. Passed.
- [x] 6 Add a teacher (TCH0011) and log in; Reset login access code works, old code rejected. Passed.
- [x] 7 Teacher published homework with a PDF and a photo; the student sees it and the photo opens. The PDF viewer opens but the test PDF is a blank page, so that part is not conclusive. "A student of a different class must not see it" was NOT tested (needs a second student in another class).
- [x] (superseded 2026-12-21: geofence saved at the institute and check-in is automatic and verified on the emulator) 8 Teacher GPS check-in was NOT tested: on the emulator, "Use Current Device Location" never returned and the app froze ("isn't responding"); the emulator then restarted. Test this on the real phone. The existing geofence (19.3833, 72.8333, 100 m) was not changed.
- [ ] 9 Change admin password: NOT run (it would change the live admin password).
- [x] 10 Offline: fixed and re-tested on the emulator. Every admin/teacher write now checks `guardOnline` first (new guards in backup, geofence, student approval/ban/new code, teacher salary/status/classes/code/delete, timetable slot, classwork), and error text goes through `friendlyError()` (`lib/core/utils/friendly_error.dart`), so no raw server address or table name is shown. With the network off, tapping "Update" on the teacher salary shows "You are offline. Reconnect to make changes." and nothing is sent.
- [x] Student screens re-checked on the emulator: My attendance, Ask a doubt chat, Announcements, Notifications all load with friendly empty states (no attendance/chat/notifications for the new test student).

**Full sweep 2026-12-21 (emulator, release build):**
- Passed: admin Fee Overview, Revenue Analytics, Attendance overview, Timetable (add slot), Announcements (class-targeted publish, student gets the bell notification), Audit Logs, Private Chat (empty), Academic Year form (not executed), Backups (manual backup went pending -> success, 44 KB; nightly backups succeeding), Security form (not executed), Student Desk (list, Banned filter, search, detail, ban); teacher Mark Attendance (banned student excluded; absence saved and shown to the student), Classwork publish (student sees it), Timetable, Salary (empty), Private Chat (empty).
- Fixed in code (needs a new release build on the real phone): student timetable card showed times, teacher and room in the wrong places (l10n arguments are alphabetical); times now show `08:00` instead of `08:00:00`.
- **Fixed in code, needs migration 025 (section 2, step 0) - students cannot see teacher names, and cannot start a doubt chat.** `teacher_profiles` is readable only by the teacher themself and the admin, so Ask a doubt -> "No teachers available", and student timetable/homework/classwork show no teacher. Needs a migration that exposes only id/name/subjects (not salary or phone). Not applied yet.
- **Fixed in code - un-ban:** banned students now show a green "Restore access" icon on their detail screen. Before: no way to un-ban a student in the app (STU0002 and now STU0003 are stuck banned). A banned student who logs in is signed straight back out to the welcome screen with no message.
- Minor: the Supabase login endpoint still issues a session to a banned student (the app signs them out, data access should be checked); announcement cards say only "SPECIFIC CLASS"; teacher/student greetings show no name; absence reason shows raw "sick"; Mark Attendance says "No active students" before a class is chosen; the teacher can publish classwork for a subject they are not assigned (Science vs Mathematics).
- Not tested: GPS check-in (test on the real phone), change admin password, promotion, a second student in another class.

Test records left in the live database: student STU0003 (`9000000001`), teacher TCH0011 (`9000000002`), one "Test homework" with 2 files, one class assignment (SSC 1st, Mathematics). Remove or deactivate them when you are done.

1. **Admin:** Login -> email/mobile + password -> dashboard (no second page). Close the app completely and reopen it: you should land on the dashboard without logging in again. Do the same as student and teacher.
2. **Add a student:** Student Desk -> add-person icon (top right) -> fill the form (a login mobile number you will remember, e.g. `9000000001`) -> ADD STUDENT. Copy the access code from the dialog.
3. **Student login:** log out -> Login -> the student's mobile number + the access code -> Student dashboard. Open Homework, Classwork, My fee status, Timetable: they should show empty messages, not errors.
4. **Lost code:** as admin open the student -> "Generate a new code" -> log in again with the new one (the old one must fail).
5. **Language:** on the Login screen tap हिन्दी, then मराठी; log in and check the dashboard follows.
6. **Teacher:** as admin choose Teacher Desk -> add a teacher (name, mobile and/or email, a 6-digit access code). Log in as that teacher with mobile/email + the access code (no second page). For a teacher created earlier: open their profile -> Reset login access code, then use the new code.
7. **Homework with files:** as the teacher create homework with a PDF and a photo; as the student open both. A student of a different class must not see it.
8. **Teacher GPS attendance:** as admin set the geofence (Geofence Settings -> use current location); as the teacher open My Attendance inside and outside the radius.
9. **Change password:** as admin open Security -> enter the current password and a new one -> log out and in with the new password.
10. **Offline:** turn on airplane mode: the offline banner shows and changes are blocked.

---

## 4. Turn on push notifications, monthly fees and backups (needs a computer with the Supabase CLI)

The code and database parts are ready. Until this is done: push notifications are not delivered and the Backup button does nothing. (The monthly-fee and reminder jobs are already scheduled in the database.)

1. No install needed: run the CLI with `npx supabase ...` (Node.js is already installed). `npm install -g supabase` is **not supported** by Supabase. On Windows, first allow npm's scripts once: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` (answer `Y`). Then `npx supabase login` and, in the project folder, `npx supabase link --project-ref rcocjtblpbbslrivqpmm`. In every command below, write `npx supabase` instead of `supabase`.
2. The two Vault secrets (`project_url`, `automation_secret`) already exist. Use the **same secret value** below.
3. Firebase Console -> Project settings -> Service accounts -> **Generate new private key** (a `.json` file; never commit it).
4. Set the function secrets:
   ```
   supabase secrets set AUTOMATION_SECRET=THE_SAME_VALUE_AS_IN_VAULT
   supabase secrets set FIREBASE_SERVICE_ACCOUNT="$(cat path/to/service-account.json)"
   ```
5. Deploy both functions:
   ```
   supabase functions deploy send-push --no-verify-jwt
   supabase functions deploy backup-trigger --no-verify-jwt
   ```
6. Verify: Admin -> Backups -> Trigger Manual Backup, wait a minute, refresh: status `success`. Post an announcement: a phone with the app should get a push.

---

## 5. Things to decide

- [x] ~~Server-side second step for teachers~~ - no longer applies: teachers log in with the access code only (2026-11-24).
- [x] (fixed by migration 021, re-verified 2026-12-21: a banned student with an old login sees 0 rows) **Banned or deactivated people** keep database access until their login expires (the app signs them out, the server does not). Say if you want a server-side block.
- [ ] **Fresh setup:** `004_seed_admin.sql` stops until its placeholder values are edited, and the `profile-photos` and `chat-files` storage buckets are not created by any migration. Only matters if you rebuild the database from scratch.

- [ ] **Hindi and Marathi wording:** ask Mrs. Gharat or a staff member to read the student screens in both languages. Send me any wording that sounds unnatural (all text is in `lib/l10n/app_hi.arb` and `app_mr.arb`).
- [ ] **Teachers adding students?** Today only the admin can (the database function is admin-only). Say the word if teachers should too.
- [ ] **Forgot-password by email:** optional. To enable it, edit the Supabase "Magic Link" email template so it contains `{{ .Token }}` and add your own SMTP sender (the built-in sender is heavily rate-limited). Students do not need it: the admin regenerates a lost code.
- [ ] **Access codes are stored readable** (admin-only) so you can show them again. Say if you would rather have them shown only once.
- [x] (done: every push is merged into `main`) **Merge the work into `main`:** the branch `feat/automation-and-release-prep` is pushed; open the pull request when you are happy.
- [ ] **Old commits:** about 16 older commits on `main` carry a "Co-Authored-By: Claude" line. Removing it means rewriting `main` and force-pushing; I will not do that without your explicit OK (and a backup branch first).

---

## 6. Release to the Play Store

**Status (2026-12-22): paused** to build the website first (it supplies the privacy policy URL and the website link Google asks for). Signing key backed up, release bundle 1.0.0+1 built and verified, store text drafted, developer account sign-up stopped at the "About you" step. Full progress, the answers for each remaining screen and the resume steps are in `C:\Users\asusm\Documents\vidyavardhini-play-store\PLAY_STORE_PROGRESS.md` (kept outside the repo because it holds personal account details).

1. Create the signing key (once; keep it safe — losing it means you cannot update the app):
   `keytool -genkey -v -keystore C:\Users\asusm\keys\vidyavardhini-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
2. Copy `android/key.properties.example` to `android/key.properties` and fill in the real path and passwords (gitignored).
3. Build: `flutter build appbundle --release` -> `build/app/outputs/bundle/release/app-release.aab`.
4. Create a Google Play Developer account (one-time US$25) at https://play.google.com/console, create the app, upload the `.aab` to **Testing -> Closed testing**, and add at least 12 testers (Gmail addresses) who stay opted in for 14 days in a row. New personal developer accounts must do this before production access is granted.
5. Add your upload key's SHA-1 to Firebase (Project settings -> Your apps -> Add fingerprint): `keytool -list -v -keystore C:\Users\asusm\keys\vidyavardhini-upload.jks -alias upload`. Re-download `google-services.json` if Firebase gives a new one.
6. Store assets: app name, short and full description, 2-8 phone screenshots, 512x512 icon, 1024x500 feature graphic, and a **privacy policy URL** (required: the app collects phone numbers, location and photos). Fill the Play **Data safety** form (phone, email, location, photos, files, FCM token).
7. The app icon and splash come from `images/logo-icon.png` (about 580 px). For a crisper icon, supply a 1024x1024 PNG and ask me to regenerate.

---

## 7. Optional / later

- Build flavors (dev/prod) if you want a separate Supabase project for testing.
- Restoring a backup is a manual database operation for now (backups are JSON files in the private `backups` storage bucket).
- Integration tests for the auth and fee-payment flows (need a test Supabase project).
- Teacher/admin working screens are English only (student and login screens are translated).
