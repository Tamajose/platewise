# Deployment and rollback

## Local setup

Use Flutter 3.50.1, Dart 3.14.0, Deno 2.9.6, Supabase CLI 2.76.15, Docker, JDK 21 and Android SDK Platform 36. The tested Android toolchain selection uses Gradle 9.5, Android Gradle Plugin 9.3.1, Platform 35 for plugins, Build Tools 36.0.0 and NDK 28.2.13676358. Check the environment with flutter doctor and install the matching Android SDK/NDK before building. Supabase local PostgreSQL is version 17. Allow disk space for Docker images and Android tools.

Run supabase start and supabase db reset at the root. Versioned migrations run in order. The reset applies supabase/seed.sql. Its source is app/assets/data/seeded_menus.json. Regenerate the seed with python3 tools/generate_seed.py after editing the catalog. For a reused dev DB apply the pending migrations without a destructive reset when keeping data matters.

Copy the Edge environment example in the local workspace. Set only the values needed for the desired functionality. Supply them to supabase functions serve platewise --env-file supabase/functions/.env.local. Use the URL and publishable key shown by supabase status for the Flutter build. Flutter can run without an AI key in live mode for data and manual entry.

    cd app
    flutter pub get --enforce-lockfile
    flutter run -d chrome --web-port 3000 \
      --dart-define=PLATEWISE_MODE=live \
      --dart-define=PLATEWISE_LOCAL_DEV=true \
      --dart-define=SUPABASE_URL=http://127.0.0.1:54321 \
      --dart-define="SUPABASE_PUBLISHABLE_KEY=replace_with_local_publishable_key"

Copy app/config/live.example.json to app/config/live.local.json to use flutter run --dart-define-from-file=config/live.local.json. The local copy is excluded from source control. Local development origins belong in PLATEWISE_ALLOWED_ORIGINS. Using an Android emulator, replace 127.0.0.1 with 10.0.2.2 and use a debug build. A Flutter web build can be served using python3 -m http.server 3000 --directory app/build/web.

## Environment inventory

| Variable | Where | Meaning |
|---|---|---|
| PLATEWISE_MODE | Flutter define | demo or live. Default demo |
| SUPABASE_URL | Flutter define and runtime | Project HTTPS URL, or explicit local host in development |
| SUPABASE_PUBLISHABLE_KEY | Flutter define | Public project key. Never use the service-role key here |
| PLATEWISE_LOCAL_DEV | Flutter define | Explicit loopback and emulator HTTP support |
| PLATEWISE_OSM_TILES | Flutter define | Optional interactive OSM standard tiles. Default schematic map |
| SUPABASE_ANON_KEY or SUPABASE_PUBLISHABLE_KEY | Edge runtime | Used with the user's verified JWT to apply RLS |
| SUPABASE_SERVICE_ROLE_KEY | Edge runtime secret | Supabase-injected key for privileged owner-scoped writes and deletion |
| OPENAI_API_KEY, GROQ_API_KEY, GEMINI_API_KEY | Edge runtime secret | Key for each provider that is used. A provider with no key is unavailable |
| PLATEWISE_AI_PROVIDER | Edge runtime | `openai` (default), `groq` or `gemini`. Another OpenAI-compatible service needs a profile in `supabase/functions/providers/registry.ts` |
| PLATEWISE_VISION_PROVIDER, PLATEWISE_TEXT_PROVIDER, PLATEWISE_SPEECH_PROVIDER | Edge runtime | Optional. Choose a different provider for one capability, such as Groq for speech and text and OpenAI for photos |
| PLATEWISE_STRUCTURED_OUTPUT | Edge runtime | `strict`, `schema`, `json` or `prompt`. How the service is asked for a structured reply. Defaults to `strict` for OpenAI, `schema` for Groq and `prompt` for Gemini |
| PLATEWISE_VISION_MODEL, PLATEWISE_TEXT_MODEL | Edge runtime | Per provider. OpenAI defaults to gpt-4.1-mini, Gemini to gemini-3.5-flash-lite. Groq defaults to `openai/gpt-oss-120b` for text and has no vision default |
| PLATEWISE_SPEECH_MODEL | Edge runtime | OpenAI defaults to gpt-4o-mini-transcribe. Groq defaults to whisper-large-v3-turbo. Gemini defaults to gemini-3.5-flash-lite and sends the recording to its own API |
| PLATEWISE_BANGLA_TEXT_ENABLED, PLATEWISE_BANGLA_SPEECH_ENABLED | Edge runtime | Opt-in after language testing with selected models |
| PLATEWISE_ALLOWED_ORIGINS | Edge runtime | Exact Flutter web origins, comma-separated |
| PLATEWISE_CLEANUP_SECRET | Edge runtime secret and scheduler secret | Random string of at least 24 characters |
| PLATEWISE_EVAL_LIVE, PLATEWISE_EVAL_URL, PLATEWISE_EVAL_PUBLISHABLE_KEY, PLATEWISE_EVAL_ACCESS_TOKEN | Evaluation runner only | Opt-in and short-lived synthetic test credentials |

## Hosted

1. Pick the Supabase project and region and enable anonymous sign-in. Set abuse controls suitable for the audience. Configure verified-email linking, custom SMTP, the Auth site URL and approved redirect origins. Verify with a dedicated test account. If the confirmation link opens a browser, return to PlateWise and check verification before setting a password.
2. Link the CLI to your project and run supabase db push for versioned migrations. Apply supabase/seed.sql to a pilot project when you want fictional venues.
3. Subscription messages: if you use Banglalink's Subscription service, apply the migration `20261127090000_subscription_events.sql`, set `SUBSCRIPTION_NOTIFY_TOKEN` to a long random value, and deploy with `supabase functions deploy subscription-notify --no-verify-jwt`. Enter `https://<project-ref>.supabase.co/functions/v1/subscription-notify?token=<the value>` as the notification URL in the Applink portal. Without the token the function answers 503.
3. Text messages: apply `20261201090000_sms_notifications.sql`. Set `APPLINK_APP_ID`, `APPLINK_PASSWORD`, `APPLINK_SMS_SOURCE` (optional: a sender alias provisioned for sending; leave it out to use the application's default sender) and, if you use a relay, `APPLINK_BASE_URL` and `APPLINK_RELAY_TOKEN`. Deploy `supabase functions deploy sms-dispatch --no-verify-jwt`, and redeploy `platewise` and `sms-receive`. Schedule `sms-dispatch` every 5 minutes with the same secret header as the cleanup job. In the SQL editor, with `pg_cron` and `pg_net` enabled and your cleanup secret stored in Vault:

   ```sql
   select cron.schedule('platewise-sms-dispatch', '*/5 * * * *', $$
     select net.http_post(
       url := 'https://<project-ref>.supabase.co/functions/v1/sms-dispatch',
       headers := jsonb_build_object('Content-Type', 'application/json',
         'x-platewise-cleanup', (select decrypted_secret from vault.decrypted_secrets where name = 'platewise_cleanup_secret')),
       body := '{}'::jsonb);
   $$);
   ```

   Summary time, water time, window and daily cap come from `SMS_SUMMARY_TIME` (default 23:30), `SMS_WATER_TIME` (default 18:30), `SMS_WINDOW_MINUTES` (default 30) and `SMS_DAILY_LIMIT` (default 0, which means no limit; set it before launch because every message is paid for). For testing, set the times a few minutes ahead, or send one person's message now with a POST to the function and the cleanup secret header: `{"kind":"summary","user":"<user id>","force":true}`. A forced send ignores the clock, the water level and earlier sends, and needs one user.
3. Set provider values through the dashboard or supabase secrets set --env-file with a private file. Estimate external spend, set the provider limits, and review supported models, retention and competition eligibility. Deploy with supabase functions deploy platewise --no-verify-jwt. This matches the config that leaves JWT validation to the handler's Auth call.
4. Verify user A/B isolation, invalid JWT, missing model fallback, hosted media deletion, email verification and upgrade in the pilot. Enable the cleanup scheduler using an HTTPS POST to the Edge endpoint and the x-platewise-cleanup secret header. Use a vault-backed secret and check the job's response. An hourly run bounds abandoned-photo retention under normal operation.
5. Set live publishable defines when building the app. Production clients use HTTPS. Review approved data retention, storage backups and legal notices before inviting users.

## Android and iOS

Run flutter build apk --release --target-platform android-arm64 from app for a demo APK. The packaged ARM64 release-mode APK uses demo signing. The default Gradle config supports demo signing. For distribution, create a private release keystore, copy android/key.properties.example to android/key.properties and configure the release signing values, then build with flutter build appbundle --release. Store the keystore and password outside the repo. Install a demo APK on an Android handset with adb install or the device's package installer and verify capture, denied permissions, microphone, location and account lifecycle on-device.

On macOS use current Xcode with the Flutter SDK and configure the Runner signing team and unique bundle identity. Run flutter build ios --release --no-codesign to check compilation, then archive with your signing setup. iOS build and device behavior remain unverified here.

## Rollback and retention

Keep an archive of each app build, schema revision and Edge bundle. To revert an Edge-only bug, deploy the previous API-compatible version with the same required secrets. For database changes, use a forward repair migration after assessing existing writes. A destructive restore may roll back user writes and requires a separately planned recovery. Keep a compatible app version during rollout and verify Auth, read and write behavior before switching traffic.

Deletion removes current application data and private objects. Database backups, any object backup copies and provider-side logs follow their own schedules and must be covered by the deployment's policy. [OpenAI data controls](https://platform.openai.com/docs/guides/your-data) · [Supabase backups](https://supabase.com/docs/guides/platform/backups) · [OSM tile policy](https://operations.osmfoundation.org/policies/tiles/)

For a full local HTTP smoke run, set PLATEWISE_BACKEND_PUBLISHABLE_KEY and run python3 tools/live_smoke.py against an isolated Supabase project. PLATEWISE_TEST_STORAGE=1 runs the additional data/account deletion checks when Storage is available. This smoke runner expects a backend without provider credentials, to test the explicit unconfigured-model response. It creates synthetic disposable guest users.

The delivery archives are named PlateWise-source.zip, PlateWise-web-demo.zip, PlateWise-UI-evidence.zip, PlateWise-demo.mp4 and PlateWise-Android-arm64.apk. Extract the web archive and serve the platewise-web-demo directory with an HTTP server. The source archive contains setup, migrations and the complete audit.
