# Handoff and demo

## Ownership

| Owner | Working area |
|---|---|
| Mahdeen Mannaf | Design, UX, accessibility and demo narrative |
| Tanvir Mahmud Hossain | Flutter routing, capture, editable screens and platform builds |
| Juhan Ahmed | SQL, Auth and Storage boundaries, provider adapters, evaluation and deployment |

Start with project-status.md and the requirement audit. Use the API contracts before changing shared fields. Regenerate sample SQL when updating the catalog. Run Flutter tests, Deno tests and SQL isolation checks before handing off a change.

## Demo script

1. Open PlateWise and select **Explore a sample day**. Point out the remaining estimate, daily range and visible Demo mode badge.
2. Open **Decide** and **Review sample menu**. The menu includes vegetable khichuri, a chicken tikka rice bowl and chicken biryani. Check portions and compare selected dishes. Read the range and fit reason. A qualifying budget fit applies to those portions.
3. Choose an option. Change its quantity from the review item's editor, then confirm. Return to Today to show the updated estimate.
4. Open **Log meal**, select **Voice** and **Use sample transcript**. Edit the text before estimating. The photo picker and live AI controls require live services. Demo sample controls disclose their source.
5. Open **Nearby** and choose **Use my location**, or select an area and choose **Search this area**. Filter the live listings by restaurant or cuisine and open directions. For the offline demo, open **Sample menus** and review a meal from the fictional catalog.
6. Add 250 ml on Today and use **Undo**, or open the Water log to edit an amount.
7. Open **Progress**. Show the historical target bars, missing-day coverage and nutrient denominators. The demo recap uses visible aggregates.
8. Open Settings. Explain private live photos, deletion controls, provenance and the app's general nutrition scope.

## Recorded fallback

Play the supplied Chromium demo recording for a credential-free fallback. It captures the running Flutter web release with demo data. For a new recording, serve the web build and run tools/web-smoke.cjs with PLATEWISE_RECORD=1 and a dedicated PLATEWISE_EVIDENCE_DIR. Install Playwright and its FFmpeg support in the tools directory. Use the capture sequence above to narrate a live recording. Keep personal profiles, commercial provider credentials and private meal photos out of any recording.
