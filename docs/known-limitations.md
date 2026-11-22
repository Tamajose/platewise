# Known limitations

## Implemented application

The demo uses fictional data, illustrative estimates, a small matching catalog and local storage. It accepts manually entered Bangla food names, while the interface is English. Demo editing and confirmation exercise the same screens and arithmetic as live data. Drafts stay in memory. Unsubmitted edits can be lost on restart. During a network outage live drafts can be edited on the current screen and require connectivity to save.

The calorie floor and upper bound form a development and pilot policy. Clinical and product review, local guidance and a device pilot are required before public release. A partially logged day offers limited coverage. Estimates and confidence labels cannot establish nutritional adequacy. No pilot or population impact has been measured.

## Optional external integrations

A Supabase project and Auth configuration enable private hosted data and email linking. AI features additionally need an authorized provider key and current model availability. Verify model request support, language quality and latency on real devices. Bangla flags default to off. The app's transcription reminder asks users to say only foods and portions. Arbitrary descriptions, media pixels, or speech may contain identifying information. Text redaction covers common email, link, name prefix and phone patterns and cannot identify every personal name. Photos and raw audio submitted to the provider follow its configured privacy controls.

Hosted cleanup needs an operator-scheduled job. A discarded draft photo is removed on normal in-app exit when possible. Unfinished uploads become sweep candidates after 24 hours. Raw speech is held in local temporary storage while recording, deleted after the request, and excluded from cloud object storage. Abrupt device termination can leave local temporary data until the operating system clears it. Inactive anonymous accounts require a deployment-level retention policy. An anonymous user who switches to another account can lose device access to their old guest session. Merging identities is excluded.

Tile attribution and optional geographical tiles use the public tile service's usage policy. Seeded restaurant data offers no current stock, hours, prices or verified nutrition. Competition API eligibility still requires the official event rulebook.

## Deferred and excluded

An authorized live restaurant feed needs provider access, data rights and a verified adapter. Food corrections are queued for review. A reviewed process to promote reference values is future work. Health-condition modes, diagnosis, treatment, wearables, payments and clinician integration are outside the project.
