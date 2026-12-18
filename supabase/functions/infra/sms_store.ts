import type { SupabaseClient } from "@supabase/supabase-js";
import { dataError } from "./supabase.ts";
import type { Kind } from "../domain/sms_notifications.ts";

/** A person's verified phone and what they opted in to. */
export type SmsContact = {
  user_id: string;
  subscriber_id: string;
  phone_hint: string | null;
  daily_summary: boolean;
  water_reminder: boolean;
  meal_log: boolean;
};

/** An estimate waiting for the person's YES. */
export type PendingMeal = { user_id: string; estimate: unknown; expires_at: string };

/** A code that was sent and not yet checked. */
export type PendingCode = {
  user_id: string;
  reference_no: string;
  phone: string;
  consent_version: string;
  expires_at: string;
  wrong_attempts: number;
};

/** One person who is due a message, with what the message needs. */
export type Candidate = {
  user_id: string;
  subscriber_id: string;
  language: "en" | "bn";
  local_day: string;
  calorie_target: number | null;
  water_goal_ml: number;
  water_ml: number;
  /** Calories burned today by logged activity, and the daily burn goal if one is set. */
  burned_kcal?: number;
  burn_target?: number | null;
  meals: { names: string[]; kcal: number }[];
};

function check(error: { code?: string; message?: string } | null) {
  if (error) dataError(error);
}

export async function getContact(admin: SupabaseClient, uid: string): Promise<SmsContact | null> {
  const { data, error } = await admin.from("sms_contacts").select(
    "user_id,subscriber_id,phone_hint,daily_summary,water_reminder,meal_log",
  ).eq("user_id", uid).maybeSingle();
  check(error);
  return data as SmsContact | null;
}

/** The person who owns this subscriber id, with the language their texts are written in. */
export async function getContactBySubscriber(
  admin: SupabaseClient,
  subscriberId: string,
): Promise<(SmsContact & { language: "en" | "bn" }) | null> {
  const { data, error } = await admin.from("sms_contacts").select(
    "user_id,subscriber_id,phone_hint,daily_summary,water_reminder,meal_log",
  ).eq("subscriber_id", subscriberId).maybeSingle();
  check(error);
  if (!data) return null;
  const profile = await admin.from("profiles").select("preferred_language").eq("user_id", data.user_id)
    .maybeSingle();
  check(profile.error);
  return { ...(data as SmsContact), language: profile.data?.preferred_language === "bn" ? "bn" : "en" };
}

/** Stores the verified phone. Both opt-ins start off. */
export async function saveContact(
  admin: SupabaseClient,
  uid: string,
  subscriberId: string,
  consentVersion: string,
  phoneHint: string | null,
) {
  const { error } = await admin.from("sms_contacts").upsert({
    user_id: uid,
    subscriber_id: subscriberId,
    phone_hint: phoneHint,
    verified_at: new Date().toISOString(),
    consented_at: new Date().toISOString(),
    consent_version: consentVersion,
    daily_summary: false,
    water_reminder: false,
    meal_log: false,
    updated_at: new Date().toISOString(),
  }, { onConflict: "user_id" });
  check(error);
}

export async function updateSettings(
  admin: SupabaseClient,
  uid: string,
  changes: { daily_summary?: boolean; water_reminder?: boolean; meal_log?: boolean },
) {
  const { error } = await admin.from("sms_contacts").update({
    ...changes,
    updated_at: new Date().toISOString(),
  }).eq("user_id", uid);
  check(error);
}

export async function deleteContact(admin: SupabaseClient, uid: string) {
  check((await admin.from("sms_contacts").delete().eq("user_id", uid)).error);
  check((await admin.from("sms_pending").delete().eq("user_id", uid)).error);
  check((await admin.from("sms_meal_pending").delete().eq("user_id", uid)).error);
}

/** Turns every opt-in off for the person who has this number. */
export async function switchOffBySubscriber(admin: SupabaseClient, subscriberId: string) {
  const { error } = await admin.from("sms_contacts").update({
    daily_summary: false,
    water_reminder: false,
    meal_log: false,
    updated_at: new Date().toISOString(),
  }).eq("subscriber_id", subscriberId);
  check(error);
}

/** Keeps the estimate for a YES, replacing any earlier one. */
export async function savePendingMeal(
  admin: SupabaseClient,
  uid: string,
  estimate: unknown,
  expiresAt: Date,
) {
  const { error } = await admin.from("sms_meal_pending").upsert({
    user_id: uid,
    estimate,
    expires_at: expiresAt.toISOString(),
    created_at: new Date().toISOString(),
  }, { onConflict: "user_id" });
  check(error);
}

/** Returns the waiting estimate and removes it, so a YES saves a meal only once. */
export async function takePendingMeal(admin: SupabaseClient, uid: string): Promise<PendingMeal | null> {
  const { data, error } = await admin.from("sms_meal_pending").delete().eq("user_id", uid).select("*")
    .maybeSingle();
  check(error);
  return data as PendingMeal | null;
}

export async function deletePendingMeal(admin: SupabaseClient, uid: string) {
  check((await admin.from("sms_meal_pending").delete().eq("user_id", uid)).error);
}

/** How many meal texts the person sent since [since]. */
export async function mealRequestsSince(admin: SupabaseClient, uid: string, since: Date): Promise<number> {
  const { count, error } = await admin.from("sms_meal_requests").select("id", { count: "exact", head: true })
    .eq("user_id", uid).gte("requested_at", since.toISOString());
  check(error);
  return count ?? 0;
}

export async function logMealRequest(admin: SupabaseClient, uid: string) {
  check((await admin.from("sms_meal_requests").insert({ user_id: uid })).error);
  // Old rows are only needed for the daily limit.
  const old = new Date(Date.now() - 3 * 86_400_000).toISOString();
  await admin.from("sms_meal_requests").delete().eq("user_id", uid).lt("requested_at", old);
}

export async function getPending(admin: SupabaseClient, uid: string): Promise<PendingCode | null> {
  const { data, error } = await admin.from("sms_pending").select("*").eq("user_id", uid).maybeSingle();
  check(error);
  return data as PendingCode | null;
}

export async function savePending(
  admin: SupabaseClient,
  uid: string,
  pending: { reference_no: string; phone: string; consent_version: string; expires_at: string },
) {
  const { error } = await admin.from("sms_pending").upsert({
    user_id: uid,
    ...pending,
    wrong_attempts: 0,
    created_at: new Date().toISOString(),
  }, { onConflict: "user_id" });
  check(error);
}

export async function deletePending(admin: SupabaseClient, uid: string) {
  check((await admin.from("sms_pending").delete().eq("user_id", uid)).error);
}

export async function addWrongAttempt(admin: SupabaseClient, uid: string, attempts: number) {
  check((await admin.from("sms_pending").update({ wrong_attempts: attempts }).eq("user_id", uid)).error);
}

/** Code requests the person made since [since], newest first. */
export async function otpRequestsSince(
  admin: SupabaseClient,
  uid: string,
  since: Date,
): Promise<Date[]> {
  const { data, error } = await admin.from("sms_otp_log").select("requested_at").eq("user_id", uid)
    .gte("requested_at", since.toISOString()).order("requested_at", { ascending: false });
  check(error);
  return (data ?? []).map((row: { requested_at: string }) => new Date(row.requested_at));
}

export async function logOtpRequest(admin: SupabaseClient, uid: string) {
  check((await admin.from("sms_otp_log").insert({ user_id: uid })).error);
  // Old rows are only needed for the daily limit.
  const old = new Date(Date.now() - 3 * 86_400_000).toISOString();
  await admin.from("sms_otp_log").delete().eq("user_id", uid).lt("requested_at", old);
}

/** The people due a message of [kind] now. */
export async function candidates(
  admin: SupabaseClient,
  args: { now: Date; kind: Kind; time: string; windowMinutes: number; user?: string; force?: boolean },
): Promise<Candidate[]> {
  const { data, error } = await admin.rpc("pw_sms_candidates", {
    p_now: args.now.toISOString(),
    p_kind: args.kind,
    p_time: args.time,
    p_window: args.windowMinutes,
    p_user: args.user ?? null,
    p_force: args.force ?? false,
  });
  check(error);
  return (data ?? []) as Candidate[];
}

/**
 * Reserves the day's message for one person. True means this run may send it.
 * A message that failed is reserved again, up to three tries, and one that is
 * sending or sent never is, so a message is never sent twice.
 */
export async function claim(admin: SupabaseClient, uid: string, kind: Kind, day: string): Promise<boolean> {
  const inserted = await admin.from("sms_outbox").insert({
    user_id: uid,
    kind,
    local_day: day,
    status: "sending",
  });
  if (!inserted.error) return true;
  if (inserted.error.code !== "23505") return dataError(inserted.error);
  const { data, error } = await admin.from("sms_outbox").select("status,attempts").eq("user_id", uid)
    .eq("kind", kind).eq("local_day", day).maybeSingle();
  check(error);
  if (!data || data.status !== "failed" || data.attempts >= 3) return false;
  const retried = await admin.from("sms_outbox").update({
    status: "sending",
    attempts: data.attempts + 1,
    updated_at: new Date().toISOString(),
  }).eq("user_id", uid).eq("kind", kind).eq("local_day", day).eq("status", "failed")
    .eq("attempts", data.attempts).select("id");
  check(retried.error);
  return (retried.data ?? []).length === 1;
}

export async function finish(
  admin: SupabaseClient,
  uid: string,
  kind: Kind,
  day: string,
  result: { status: "sent" | "failed"; requestId?: string; errorCode?: string },
) {
  const { error } = await admin.from("sms_outbox").update({
    status: result.status,
    request_id: result.requestId ?? null,
    error_code: result.errorCode ?? null,
    updated_at: new Date().toISOString(),
  }).eq("user_id", uid).eq("kind", kind).eq("local_day", day);
  check(error);
}

/** How many messages were reserved in the last 24 hours, for the daily limit. */
export async function sentInLastDay(admin: SupabaseClient): Promise<number> {
  const { count, error } = await admin.from("sms_outbox").select("id", { count: "exact", head: true })
    .gte("created_at", new Date(Date.now() - 86_400_000).toISOString());
  check(error);
  return count ?? 0;
}
