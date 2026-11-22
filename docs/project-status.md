# PlateWise project status

The supplied build brief governs scope. The SRS and idea document are linked by requirement ID in the audit. All three implementation sprints produced source and tests. Pilot verification remains open for live AI and physical-device workflows.

| Sprint | Delivered | Verification boundary |
|---|---|---|
| 1 | Guest profiles, private media policy, photo/text/manual entry, edit and confirm, Today | Flutter, Deno, PostgreSQL and Chromium. Live vision and device capture need a pilot |
| 2 | Decide, menu review, seeded nearby menus, speech integration and fixtures | Stable ranking, sanitization and nearby verified locally. Live OCR, speech and Bangla need a configured provider |
| 3 | Water, weekly data, adult energy, account linking, privacy, CI and release packages | GoTrue, authenticated Edge API, RLS, widget/browser checks and an ARM64 Android APK with verified demo signing. Hosted Storage, SMTP and physical-device results remain open |

Source layout for design handoff is app/lib/features and docs/design-system.md. Contract changes affect the shared Dart models, Deno schemas, and SQL migrations. Start with docs/test-report.md for commands and checks, then use docs/deployment.md for an isolated live pilot.

Mahdeen Mannaf owns product design and UX. Tanvir Mahmud Hossain owns Flutter. Juhan Ahmed owns AI and backend.
