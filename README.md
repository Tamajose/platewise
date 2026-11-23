# PlateWise

AI decision support for what to eat, before you eat. Compare portions and calorie ranges, review an estimate, and confirm the meal to add it to a private log.

## Run the demo

Extract the web demo ZIP, open PowerShell in the extracted folder, and run the included launcher with your Conda Python. The launcher opens PlateWise in your browser.

    python .\run_platewise.py

To run from source, use Flutter 3.50.1 stable and Dart 3.14.0. The demo runs without accounts or external API credentials.

    cd app
    flutter pub get --enforce-lockfile
    flutter run -d chrome --web-port 3000 --dart-define=PLATEWISE_MODE=demo

Choose **Explore a sample day** for labeled sample history or **Set up my profile** for an empty log. Demo text estimation uses a small, documented lookup. The sample photo, menu and transcript each have their own labeled entry point. Added demo entries live on the device or in the browser profile.

Open **Nearby** and choose **Use my location** to search live OpenStreetMap listings. You can filter by restaurant or cuisine and open directions for any result. On the web, location permission requires HTTPS or localhost. Nearby search needs an internet connection and works in both app modes. Demo mode keeps an optional offline **Sample menus** view.

## Run the live application

Start the Supabase development stack from the repository root.

    supabase start
    supabase db reset
    supabase functions serve platewise --env-file supabase/functions/.env.local

Use a private local copy of supabase/functions/.env.example for optional AI settings. Supply only the Supabase URL and publishable key to Flutter. Android emulator uses 10.0.2.2 for the host. Use HTTPS for a hosted project. See [deployment instructions](docs/deployment.md) for flags, SMTP, Android signing, cleanup, limits, and rollback.

- [Architecture](docs/architecture.md) and [API v1](docs/api-contracts.md)
- [Requirements traceability](docs/requirements-traceability.md) and [decisions](docs/decisions.md)
- [Design system](docs/design-system.md) and [credits](docs/credits.md)
- [Test report](docs/test-report.md), [known limitations](docs/known-limitations.md), and [handoff](docs/handoff.md)
- [Project status](docs/project-status.md) and [evaluation](docs/evaluation.md)

## Ownership

Mahdeen Mannaf owns product design and UX. Tanvir Mahmud Hossain owns Flutter. Juhan Ahmed owns AI and backend.
