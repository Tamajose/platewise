import { parseClock } from "../domain/sms_notifications.ts";
import { env } from "../infra/config.ts";
import * as store from "../infra/sms_store.ts";
import { adminClient } from "../infra/supabase.ts";
import { createDispatchHandler } from "../platewise/dispatch_handler.ts";
import { createSmsProvider } from "../providers/applink.ts";

const number = (value: string | undefined, fallback: number) => {
  const parsed = Number(value);
  return Number.isInteger(parsed) && parsed > 0 ? parsed : fallback;
};

/** A whole number of zero or more, where 0 switches the limit off. */
const count = (value: string | undefined, fallback: number) => {
  const parsed = Number(value);
  return value?.trim() && Number.isInteger(parsed) && parsed >= 0 ? parsed : fallback;
};

Deno.serve(createDispatchHandler({
  secret: () => env("PLATEWISE_CLEANUP_SECRET"),
  now: () => new Date(),
  settings: () => ({
    summary: parseClock(env("SMS_SUMMARY_TIME")) ?? "23:30:00",
    water: parseClock(env("SMS_WATER_TIME")) ?? "18:30:00",
    windowMinutes: number(env("SMS_WINDOW_MINUTES"), 30),
    dailyLimit: count(env("SMS_DAILY_LIMIT"), 0),
  }),
  sms: createSmsProvider(env),
  store: {
    candidates: (args) => store.candidates(adminClient(), args),
    claim: (uid, kind, day) => store.claim(adminClient(), uid, kind, day),
    finish: (uid, kind, day, result) => store.finish(adminClient(), uid, kind, day, result),
    sentInLastDay: () => store.sentInLastDay(adminClient()),
  },
}));
