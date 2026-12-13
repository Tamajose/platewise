import { z } from "zod";
import { ApiError, fail } from "../domain/contracts.ts";
import type { Services } from "../domain/ports.ts";
import { consentVersion, normalizePhone, phoneHint } from "../domain/sms_notifications.ts";
import * as realStore from "../infra/sms_store.ts";
import type { Session } from "../infra/supabase.ts";

/** The checks and limits on phone verification. */
export const codeLifetimeMs = 5 * 60_000;
export const requestCooldownMs = 60_000;
/**
 * Codes one person may ask for in 24 hours. 0 means no limit, which is how it is
 * switched off while the carrier is being tested. Set it back to 5 before launch,
 * because every code is a paid message.
 */
export const requestsPerDay = 0;
export const wrongAttemptsAllowed = 5;

export const smsActions = {
  sms_status: z.strictObject({}),
  phone_request_code: z.strictObject({
    phone: z.string().trim().min(6).max(24),
    consent: z.literal(true),
  }),
  phone_verify_code: z.strictObject({ code: z.string().regex(/^\d{4,8}$/) }),
  sms_settings: z.strictObject({
    daily_summary: z.boolean().optional(),
    water_reminder: z.boolean().optional(),
    meal_log: z.boolean().optional(),
  }).refine((value) =>
    value.daily_summary !== undefined || value.water_reminder !== undefined || value.meal_log !== undefined
  ),
  phone_remove: z.strictObject({}),
};
export type SmsAction = keyof typeof smsActions;

/** What these actions read and write, so a test can supply its own. */
export type SmsDeps = { store: typeof realStore; now: () => Date; codesPerDay: number };
const defaults: SmsDeps = { store: realStore, now: () => new Date(), codesPerDay: requestsPerDay };

/** What the app needs to draw the Text messages card. */
export async function smsStatus(session: Session, services: Services, deps = defaults) {
  const contact = await deps.store.getContact(session.admin, session.uid);
  const pending = contact ? null : await deps.store.getPending(session.admin, session.uid);
  return {
    available: services.phone.available(),
    can_send: services.sms.available(),
    verified: contact !== null,
    phone_hint: contact?.phone_hint ?? null,
    daily_summary: contact?.daily_summary ?? false,
    water_reminder: contact?.water_reminder ?? false,
    meal_log: contact?.meal_log ?? false,
    code_pending: pending !== null && new Date(pending.expires_at) > deps.now(),
  };
}

/** Sends a verification code, within the limits that keep paid messages in check. */
export async function requestCode(
  session: Session,
  services: Services,
  input: z.infer<typeof smsActions.phone_request_code>,
  deps = defaults,
) {
  const { admin, uid } = session;
  if (!services.phone.available()) {
    fail("PHONE_UNAVAILABLE", "Phone verification is unavailable here.", 503);
  }
  const phone = normalizePhone(input.phone);
  if (!phone) return fail("INVALID_PHONE", "Enter a Banglalink mobile number, such as 01912345678.");
  const now = deps.now();
  const recent = await deps.store.otpRequestsSince(admin, uid, new Date(now.getTime() - 86_400_000));
  if (deps.codesPerDay > 0 && recent.length >= deps.codesPerDay) {
    fail("CODE_LIMIT", "Too many codes were requested today. Try again tomorrow.", 429);
  }
  if (recent[0] && now.getTime() - recent[0].getTime() < requestCooldownMs) {
    fail("CODE_COOLDOWN", "Wait a minute before asking for another code.", 429, true);
  }
  // Counted before the send, so a failing carrier cannot be used to send without limit.
  await deps.store.logOtpRequest(admin, uid);
  const { referenceNo } = await services.phone.requestOtp(phone);
  await deps.store.savePending(admin, uid, {
    reference_no: referenceNo,
    phone,
    consent_version: consentVersion,
    expires_at: new Date(now.getTime() + codeLifetimeMs).toISOString(),
  });
  return { expires_in_seconds: codeLifetimeMs / 1000 };
}

/** Checks the code and, when it is right, stores the verified phone. */
export async function verifyCode(
  session: Session,
  services: Services,
  input: z.infer<typeof smsActions.phone_verify_code>,
  deps = defaults,
) {
  const { admin, uid } = session;
  const pending = await deps.store.getPending(admin, uid);
  if (!pending || new Date(pending.expires_at) <= deps.now()) {
    if (pending) await deps.store.deletePending(admin, uid);
    return fail("CODE_EXPIRED", "That code has expired. Ask for a new one.", 410);
  }
  if (pending.wrong_attempts >= wrongAttemptsAllowed) {
    await deps.store.deletePending(admin, uid);
    return fail("CODE_ATTEMPTS", "Too many wrong codes. Ask for a new one.", 429);
  }
  let verified: { subscriberId: string };
  try {
    verified = await services.phone.verifyOtp(pending.reference_no, input.code);
  } catch (error) {
    if (error instanceof ApiError && error.code === "E1850") {
      await deps.store.addWrongAttempt(admin, uid, pending.wrong_attempts + 1);
      return fail("CODE_INVALID", "That code is not right. Check it and try again.");
    }
    if (error instanceof ApiError && error.code === "E1851") {
      await deps.store.deletePending(admin, uid);
      return fail("CODE_EXPIRED", "That code has expired. Ask for a new one.", 410);
    }
    throw error;
  }
  try {
    await deps.store.saveContact(
      admin,
      uid,
      verified.subscriberId,
      pending.consent_version,
      phoneHint(pending.phone),
    );
  } catch (error) {
    if (error instanceof ApiError && error.code === "CONFLICT") {
      fail("PHONE_IN_USE", "This number is already linked to another account.", 409);
    }
    throw error;
  }
  await deps.store.deletePending(admin, uid);
  return await smsStatus(session, services, deps);
}

/** Switches the daily summary or the water reminder on or off. */
export async function changeSettings(
  session: Session,
  services: Services,
  input: z.infer<typeof smsActions.sms_settings>,
  deps = defaults,
) {
  const contact = await deps.store.getContact(session.admin, session.uid);
  if (!contact) return fail("PHONE_REQUIRED", "Verify your phone number first.", 409);
  const turningOn = input.daily_summary === true || input.water_reminder === true ||
    input.meal_log === true;
  if (turningOn && !services.sms.available()) {
    fail("SMS_UNAVAILABLE", "Text messages are unavailable here.", 503);
  }
  await deps.store.updateSettings(session.admin, session.uid, {
    ...(input.daily_summary === undefined ? {} : { daily_summary: input.daily_summary }),
    ...(input.water_reminder === undefined ? {} : { water_reminder: input.water_reminder }),
    ...(input.meal_log === undefined ? {} : { meal_log: input.meal_log }),
  });
  return await smsStatus(session, services, deps);
}

/** Forgets the phone and opts it out of the carrier's subscription. */
export async function removePhone(session: Session, services: Services, deps = defaults) {
  const contact = await deps.store.getContact(session.admin, session.uid);
  if (contact) {
    try {
      await services.subscriptions.unregister(contact.subscriber_id);
    } catch {
      // The phone is forgotten here whether or not the carrier could be told.
    }
  }
  await deps.store.deleteContact(session.admin, session.uid);
  return await smsStatus(session, services, deps);
}
