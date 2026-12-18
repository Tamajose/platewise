import { ApiError } from "../domain/contracts.ts";
import type { SmsProvider } from "../domain/ports.ts";
import { buildSummary, buildWaterReminder, type Kind } from "../domain/sms_notifications.ts";
import { secretsMatch } from "../domain/subscription_event.ts";
import type { Candidate } from "../infra/sms_store.ts";
import { readLimited } from "../infra/web.ts";

/** What the dispatcher reads and writes, so tests can supply it. */
export type DispatchStore = {
  candidates(
    args: { now: Date; kind: Kind; time: string; windowMinutes: number; user?: string; force?: boolean },
  ): Promise<Candidate[]>;
  claim(uid: string, kind: Kind, day: string): Promise<boolean>;
  finish(
    uid: string,
    kind: Kind,
    day: string,
    result: { status: "sent" | "failed"; requestId?: string; errorCode?: string },
  ): Promise<void>;
  sentInLastDay(): Promise<number>;
};

export type DispatchServices = {
  /** The secret the caller must send. Unset means the endpoint is switched off. */
  secret: () => string | undefined;
  now: () => Date;
  /** Local send times as HH:MM:SS, the length of the sending window, and the daily cap. */
  /** [dailyLimit] is the most messages sent in 24 hours, and 0 means no limit. */
  settings: () => { summary: string; water: string; windowMinutes: number; dailyLimit: number };
  sms: SmsProvider;
  store: DispatchStore;
};

type Tally = { due: number; sent: number; failed: number; skipped: number; limited: boolean };

const reply = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

const message = (kind: Kind, person: Candidate) =>
  kind === "summary"
    ? buildSummary(person.language, {
      intake: person.meals.reduce((sum, meal) => sum + meal.kcal, 0),
      intakeTarget: person.calorie_target,
      burned: person.burned_kcal ?? 0,
      burnTarget: person.burn_target ?? null,
    })
    : buildWaterReminder(person.language, person.water_ml, person.water_goal_ml);

/**
 * Sends the due text messages. A scheduler calls it every few minutes with the
 * shared secret in `x-platewise-cleanup`. Each call looks at who is due at their
 * own local time, reserves the day's message so it can be sent only once, sends
 * it, and records the outcome. The reply holds counts only, never numbers or text.
 *
 * For testing, `{ "kind": "summary", "user": "<id>", "force": true }` sends one
 * person's message now, ignoring the clock, the water level and earlier sends.
 */
export function createDispatchHandler(services: DispatchServices) {
  return async (request: Request) => {
    const id = crypto.randomUUID();
    try {
      if (request.method !== "POST") return reply(405, { error: "Use POST." });
      const expected = services.secret();
      if (!expected) return reply(503, { error: "Not available." });
      if (!secretsMatch(request.headers.get("x-platewise-cleanup"), expected)) {
        return reply(401, { error: "Not authorised." });
      }
      let options: { kind?: unknown; user?: unknown; force?: unknown; now?: unknown } = {};
      const raw = new TextDecoder().decode(await readLimited(request, 4 * 1024)).trim();
      if (raw) {
        try {
          options = JSON.parse(raw);
        } catch {
          return reply(400, { error: "Send a JSON object." });
        }
      }
      const kinds: Kind[] = options.kind === "summary" || options.kind === "water"
        ? [options.kind]
        : ["summary", "water"];
      const user = typeof options.user === "string" ? options.user : undefined;
      const force = options.force === true;
      if (force && !user) return reply(400, { error: "A forced send needs one user." });
      if (!services.sms.available()) return reply(503, { error: "Text messages are unavailable." });
      const now = typeof options.now === "string" && !Number.isNaN(Date.parse(options.now))
        ? new Date(options.now)
        : services.now();
      const { summary, water, windowMinutes, dailyLimit } = services.settings();
      const result: Record<string, Tally> = {};
      const capped = dailyLimit > 0;
      let used = force || !capped ? 0 : await services.store.sentInLastDay();
      for (const kind of kinds) {
        const tally: Tally = { due: 0, sent: 0, failed: 0, skipped: 0, limited: false };
        result[kind] = tally;
        const people = await services.store.candidates({
          now,
          kind,
          time: kind === "summary" ? summary : water,
          windowMinutes,
          user,
          force,
        });
        tally.due = people.length;
        for (const person of people) {
          if (!force && capped && used >= dailyLimit) {
            tally.limited = true;
            tally.skipped++;
            continue;
          }
          if (!force && !await services.store.claim(person.user_id, kind, person.local_day)) {
            tally.skipped++;
            continue;
          }
          used++;
          try {
            const sent = await services.sms.send(person.subscriber_id, message(kind, person));
            if (!force) {
              await services.store.finish(person.user_id, kind, person.local_day, {
                status: "sent",
                requestId: sent.requestId,
              });
            }
            tally.sent++;
          } catch (error) {
            const code = error instanceof ApiError ? error.code : "UNKNOWN";
            console.error("sms_dispatch_failed", id, kind, code);
            if (!force) {
              await services.store.finish(person.user_id, kind, person.local_day, {
                status: "failed",
                errorCode: code,
              }).catch(() => undefined);
            }
            tally.failed++;
          }
        }
      }
      return reply(200, { ok: true, result });
    } catch (error) {
      console.error("sms_dispatch_internal", id, error instanceof ApiError ? error.code : "unknown");
      return reply(500, { error: "Try again." });
    }
  };
}
