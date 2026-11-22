# PlateWise verification report

22 November 2026, Asia/Dhaka. Flutter 3.50.1 / Dart 3.14.0, Deno 2.9.6, PostgreSQL 17.12, GoTrue v2.187.0, PostgREST v14.18, Chromium and Playwright 1.65.1. Verification used synthetic profiles and demo data.

## Sprint 1 — Foundation and meal logging

Delivered the guest session, profile, pilot safety rules, private photo bucket, photo/text actions, edit and confirm flow, and Today. Relevant files are core migration 20261122080100_core.sql, core contract and provider modules, app/lib/core, app/lib/features/onboarding, meal_logging and dashboard.

- Flutter arithmetic tests covered BMI, inch/pound conversions, boundary values, midpoint sums, negative remaining and nullable nutrients.
- Deno checked model output bounds, source redaction, private metadata removal, private path ownership, transient retry and missing-token handling.
- A real PostgreSQL 17 SQL integration script verified two-user row and media-metadata isolation, duplicate confirmation, stale edits, delete outbox scheduling and quota rejection. It used Auth and Storage compatibility schemas for that run.
- Local Auth and PostgREST additionally backed the real Deno Edge handler. The smoke test confirmed profile isolation, under-floor rejection, actual manual confirmation and deletion, duplicate submission under concurrency, and a visible missing-provider response.
- Chromium rendered onboarding, populated Today, capture and review. The browser demonstration uses labeled sample data. Live vision and photo-to-result performance still need a configured provider and physically captured meals. Device camera denial remains pending.

## Sprint 2 — Decide, nearby and voice

Delivered photo slots, partial outcomes, deterministic comparison, menu text review, seeded maps and list results, speech upload and editable transcripts, and evaluation fixtures. Relevant files are app/lib/features/comparison, nearby and meal_logging/voice_input.dart, decision.ts, audio.ts, seed.sql and testdata/local-meals.json.

- Deno and Dart tested stable ties, full-range budget overlap, no-budget outcomes, Haversine distance, radius and sort order. Per-option ownership failure left valid entries intact. The menu sanitizer rejected prices as calories and stripped a link. Speech tests checked container signatures.
- The authenticated local API compared reviewed menu calories and returned ordered seeded nearby results. Chromium rendered comparison input, ranked results, menu review and the schematic map with seeded meal suggestions.
- The fixture inventory ran without provider requests and returned six composition-backed text cases and eighteen illustrative descriptions. Accuracy and live vision/voice latency were unmeasured. Physical recording, live menu OCR, Bangla provider performance and competition eligibility require external verification.

## Sprint 3 — Progress, privacy and release

Delivered hydration presets, custom water measurements and undo/edit/delete, seven-day charts and summaries, target snapshots, adult energy estimates, linked accounts, data/account controls and cleanup, documentation, CI and packaging. Relevant files are app/lib/features/hydration, weekly, auth and settings, progress_privacy.sql, progress.ts, privacy.ts and the workflow under .github/workflows.

- The aggregate tests exercised Dhaka and New York day boundaries, missing logs, historical targets, overlap, unknown nutrient handling, hydration and the Mifflin–St Jeor formula. The summary candidate facts came from known aggregates.
- PostgreSQL verified water idempotency and deletion tombstones, correction consent and withdrawal, and erasure refusing to finalize with an owned Storage object still recorded. The Deno failure/retry test verified ordering across simulated Storage and hard Auth deletion. Production Storage object deletion and backup retention still need integration verification.
- A local GoTrue email test verified guest upgrade with the same ID and profile, conflict handling, a password sign-in and a separate guest after sign-out. Autoconfirm was enabled in the disposable local service. Hosted email delivery and callbacks remain unverified.
- Flutter widget checks covered loading, an explicit connection error, fallback, and a 320×720 logical viewport at 1.7× text scale. A separate widget test exercised a long food name with keyboard insets. A header overflow discovered during the large-text check was fixed and retested. Chromium covered the device-size demo flows and contributed screenshots. Physical camera, microphone, GPS, TalkBack and VoiceOver remain pending.
- The final source scan checked common AI provider keys, service-role and JWT tokens, AWS access key patterns and private-key headers. Review the dependency inventory and bundled Flutter notices for attribution. CI is defined and its checks ran locally. Remote CI has no configured repository in this workspace.

## Commands and results

| Command or check | Observed result |
|---|---|
| flutter pub get and Dart format | Resolved the lock; formatted Dart app and test sources |
| flutter analyze | Passed with no issues |
| flutter test --no-pub | 11 tests passed |
| flutter build web --no-pub --no-web-resources-cdn --release | Release web app built with local web resources |
| deno fmt --check, deno lint, deno check | Passed |
| deno test --allow-env --config supabase/functions/deno.json supabase/functions/_shared | 15 tests passed |
| Fresh migrations, generated SQL seed, supabase/tests/core.sql and privacy.sql | Passed in PostgreSQL 17 |
| tools/auth_smoke.py | Passed against disposable local GoTrue with email autoconfirm |
| tools/live_smoke.py | Passed against the real Deno handler, GoTrue, PostgreSQL and PostgREST; Storage-dependent cases gated off |
| Full Supabase CLI startup | Blocked by image unpack space. The separate Storage image also exceeded available space |
| flutter build apk --release --target-platform android-arm64 | Passed. 23.1 MB PlateWise 1.0.0 release-mode APK with demo signing. APK v2 signature and ARM64 AOT contents verified |
| Android device and iOS | No physical Android test device or macOS/Xcode build environment was available |
| Hosted services, live AI and Bangla | Pending production credentials and provider verification |
| tools/web-smoke.cjs | Passed in Chromium at 402×870 and 320×700. No JavaScript page errors |
| tools/browser-input-smoke.cjs | Passed. Edited sample transcript reached text estimation. Simulated geolocation denial left the manual selection available |
| Demo recording and UI evidence | 26.72-second H.264 playback check passed. Seventeen screenshots for all main views and representative states |

## Performance observed

The browser smoke yielded 205 ms from confirm click through an updated Today with the new meal. It took 6,818 ms from a cold browser navigation to confirmation and the displayed new entry. The run used a local HTTP server, seeded meals, local browser preferences and scripted interactions. These timings do not establish live provider, hosted dashboard or physical-device performance.

The SRS pilot targets remain under 15 s for photo-to-result, within 1 s for dashboard refresh, and under 2 min for a new user's first meal. The local media fixture and browser timing exclude provider calls. The first-meal timing uses the sample profile shortcut. Fifteen reported Deno tests used injected provider responses or deterministic contracts. The separate authenticated smoke runs reached PostgreSQL through actual GoTrue and PostgREST.

## Android build observations

The first attempts encountered temporary storage and JDK provisioning limits. A direct Gradle invocation and a Flutter invocation with no-pub reused a generated test-plugin registration. The standard Flutter release command regenerated the proper bindings and completed in the configured Linux toolchain. Android uses API 36 for the app and adds API 35 for a plugin, with JDK 21, NDK 28.2.13676358 and CMake 3.22.1. Flutter emitted a transitive Cupertino icon font warning. APK signature, package name, release-mode asset bundle and ARM64 AOT contents were verified. Physical device installation and camera, microphone and permission tests remain open.
