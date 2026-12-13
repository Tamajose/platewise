import assert from "node:assert/strict";
import { ApiError } from "../domain/contracts.ts";
import type { Services } from "../domain/ports.ts";
import type { PendingCode, SmsContact } from "../infra/sms_store.ts";
import type { Session } from "../infra/supabase.ts";
import { changeSettings, removePhone, requestCode, smsActions, smsStatus, verifyCode } from "./sms.ts";

/** An in-memory stand-in for the database tables. */
function fakeStore() {
  const state = {
    contact: null as SmsContact | null,
    pending: null as PendingCode | null,
    log: [] as Date[],
    taken: false,
  };
  const store = {
    getContact: () => Promise.resolve(state.contact),
    saveContact: (
      _a: unknown,
      uid: string,
      subscriberId: string,
      _consent: string,
      hint: string | null,
    ) => {
      if (state.taken) return Promise.reject(new ApiError("CONFLICT", "taken", 409));
      state.contact = {
        user_id: uid,
        subscriber_id: subscriberId,
        phone_hint: hint,
        daily_summary: false,
        water_reminder: false,
        meal_log: false,
      };
      return Promise.resolve();
    },
    updateSettings: (_a: unknown, _u: string, changes: Partial<SmsContact>) => {
      state.contact = { ...state.contact!, ...changes };
      return Promise.resolve();
    },
    deleteContact: () => {
      state.contact = null;
      state.pending = null;
      return Promise.resolve();
    },
    getPending: () => Promise.resolve(state.pending),
    savePending: (_a: unknown, uid: string, p: Omit<PendingCode, "user_id" | "wrong_attempts">) => {
      state.pending = { user_id: uid, wrong_attempts: 0, ...p };
      return Promise.resolve();
    },
    deletePending: () => {
      state.pending = null;
      return Promise.resolve();
    },
    addWrongAttempt: (_a: unknown, _u: string, n: number) => {
      state.pending = { ...state.pending!, wrong_attempts: n };
      return Promise.resolve();
    },
    otpRequestsSince: (_a: unknown, _u: string, since: Date) =>
      Promise.resolve(state.log.filter((d) => d >= since).sort((a, b) => b.getTime() - a.getTime())),
    logOtpRequest: () => {
      state.log.push(clock.time);
      return Promise.resolve();
    },
  };
  return { state, store: store as unknown as typeof import("../infra/sms_store.ts") };
}

const clock = { time: new Date("2026-12-01T10:00:00Z") };
const session = { uid: "u1", admin: {}, client: {} } as unknown as Session;

function services(
  options: { verify?: () => Promise<{ subscriberId: string; subscriptionStatus: string }>; sms?: boolean } =
    {},
) {
  const calls = { requested: [] as string[], unregistered: [] as string[] };
  const value: Services = {
    ai: {} as Services["ai"],
    flags: { banglaText: false, banglaSpeech: false },
    phone: {
      available: () => true,
      requestOtp: (id) => {
        calls.requested.push(id);
        return Promise.resolve({ referenceNo: "ref-1" });
      },
      verifyOtp: options.verify ??
        (() => Promise.resolve({ subscriberId: "tel:8801712345678", subscriptionStatus: "REGISTERED" })),
    },
    sms: { available: () => options.sms ?? true, send: () => Promise.resolve({ requestId: "r" }) },
    subscriptions: {
      available: () => true,
      unregister: (id) => {
        calls.unregistered.push(id);
        return Promise.resolve({ subscriptionStatus: "UNREGISTERED" });
      },
    },
  };
  return { value, calls };
}

const consent = { consent: true as const };

function setup(options?: Parameters<typeof services>[0]) {
  clock.time = new Date("2026-12-01T10:00:00Z");
  const { state, store } = fakeStore();
  const deps = { store, now: () => clock.time, codesPerDay: 5 };
  return { state, deps, ...services(options) };
}

Deno.test("input is checked before anything is sent", () => {
  assert.ok(smsActions.phone_request_code.safeParse({ phone: "01712345678", consent: true }).success);
  assert.ok(!smsActions.phone_request_code.safeParse({ phone: "01712345678", consent: false }).success);
  assert.ok(!smsActions.phone_request_code.safeParse({ phone: "01712345678" }).success);
  assert.ok(smsActions.phone_verify_code.safeParse({ code: "123456" }).success);
  assert.ok(!smsActions.phone_verify_code.safeParse({ code: "12ab" }).success);
  assert.ok(!smsActions.sms_settings.safeParse({}).success);
  assert.ok(smsActions.sms_settings.safeParse({ water_reminder: true }).success);
});

Deno.test("a code goes to the normalised number, and the reference stays on the server", async () => {
  const { value, calls, deps, state } = setup();
  const reply = await requestCode(session, value, { phone: "017 1234 5678", ...consent }, deps);
  assert.deepEqual(calls.requested, ["8801712345678"]);
  assert.deepEqual(reply, { expires_in_seconds: 300 });
  assert.equal(state.pending?.reference_no, "ref-1");
  assert.ok(!JSON.stringify(reply).includes("ref-1"));
});

Deno.test("a number that is not a mobile number is refused before sending", async () => {
  const { value, calls, deps } = setup();
  await assert.rejects(() => requestCode(session, value, { phone: "12345", ...consent }, deps), {
    code: "INVALID_PHONE",
  });
  assert.equal(calls.requested.length, 0);
});

Deno.test("codes are limited by a cooldown and a daily cap", async () => {
  const { value, deps: base } = setup();
  const deps = { ...base, codesPerDay: 5 };
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  await assert.rejects(() => requestCode(session, value, { phone: "01712345678", ...consent }, deps), {
    code: "CODE_COOLDOWN",
  });
  for (let i = 0; i < 4; i++) {
    clock.time = new Date(clock.time.getTime() + 61_000);
    await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  }
  clock.time = new Date(clock.time.getTime() + 61_000);
  await assert.rejects(() => requestCode(session, value, { phone: "01712345678", ...consent }, deps), {
    code: "CODE_LIMIT",
  });
});

Deno.test("with the daily cap off, only the cooldown limits codes", async () => {
  const { value, deps: base } = setup();
  const deps = { ...base, codesPerDay: 0 };
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  await assert.rejects(() => requestCode(session, value, { phone: "01712345678", ...consent }, deps), {
    code: "CODE_COOLDOWN",
  });
  for (let i = 0; i < 8; i++) {
    clock.time = new Date(clock.time.getTime() + 61_000);
    await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  }
});

Deno.test("the right code stores the phone with both opt-ins off", async () => {
  const { value, deps, state } = setup();
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  const status = await verifyCode(session, value, { code: "123456" }, deps);
  assert.equal(status.verified, true);
  assert.equal(status.phone_hint, "678");
  assert.equal(status.daily_summary, false);
  assert.equal(status.water_reminder, false);
  assert.equal(state.pending, null);
});

Deno.test("a wrong code is counted, and too many wrong codes end the attempt", async () => {
  const { value, deps, state } = setup({
    verify: () => Promise.reject(new ApiError("E1850", "wrong", 400)),
  });
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  for (let i = 0; i < 5; i++) {
    await assert.rejects(() => verifyCode(session, value, { code: "000000" }, deps), {
      code: "CODE_INVALID",
    });
  }
  assert.equal(state.pending?.wrong_attempts, 5);
  await assert.rejects(() => verifyCode(session, value, { code: "000000" }, deps), { code: "CODE_ATTEMPTS" });
  assert.equal(state.pending, null);
});

Deno.test("an expired code asks for a new one", async () => {
  const { value, deps } = setup();
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  clock.time = new Date(clock.time.getTime() + 6 * 60_000);
  await assert.rejects(() => verifyCode(session, value, { code: "123456" }, deps), { code: "CODE_EXPIRED" });
  await assert.rejects(() => verifyCode(session, value, { code: "123456" }, deps), { code: "CODE_EXPIRED" });
});

Deno.test("the carrier saying the code expired also clears it", async () => {
  const { value, deps, state } = setup({ verify: () => Promise.reject(new ApiError("E1851", "x", 400)) });
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  await assert.rejects(() => verifyCode(session, value, { code: "123456" }, deps), { code: "CODE_EXPIRED" });
  assert.equal(state.pending, null);
});

Deno.test("a number already linked to another account is refused", async () => {
  const { value, deps, state } = setup();
  state.taken = true;
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  await assert.rejects(() => verifyCode(session, value, { code: "123456" }, deps), { code: "PHONE_IN_USE" });
});

Deno.test("the two opt-ins change separately, and need a verified phone", async () => {
  const { value, deps } = setup();
  await assert.rejects(() => changeSettings(session, value, { daily_summary: true }, deps), {
    code: "PHONE_REQUIRED",
  });
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  await verifyCode(session, value, { code: "123456" }, deps);
  const first = await changeSettings(session, value, { daily_summary: true }, deps);
  assert.deepEqual([first.daily_summary, first.water_reminder], [true, false]);
  const second = await changeSettings(session, value, { water_reminder: true }, deps);
  assert.deepEqual([second.daily_summary, second.water_reminder], [true, true]);
  const off = await changeSettings(session, value, { daily_summary: false }, deps);
  assert.deepEqual([off.daily_summary, off.water_reminder], [false, true]);
});

Deno.test("messages cannot be switched on where sending is unavailable", async () => {
  const { value, deps } = setup({ sms: false });
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  await verifyCode(session, value, { code: "123456" }, deps);
  await assert.rejects(() => changeSettings(session, value, { daily_summary: true }, deps), {
    code: "SMS_UNAVAILABLE",
  });
  assert.equal((await changeSettings(session, value, { daily_summary: false }, deps)).daily_summary, false);
});

Deno.test("removing the phone forgets it and tells the carrier", async () => {
  const { value, calls, deps, state } = setup();
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  await verifyCode(session, value, { code: "123456" }, deps);
  const status = await removePhone(session, value, deps);
  assert.equal(status.verified, false);
  assert.equal(state.contact, null);
  assert.deepEqual(calls.unregistered, ["tel:8801712345678"]);
});

Deno.test("the status shows a pending code and nothing private", async () => {
  const { value, deps } = setup();
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  const status = await smsStatus(session, value, deps);
  assert.equal(status.code_pending, true);
  assert.equal(status.verified, false);
  assert.ok(!JSON.stringify(status).includes("8801712345678"));
});

Deno.test("the shown digits come from the typed number, never from a masked subscriber id", async () => {
  const masked = "tel:YjYy9a8c71Z0QxN4ZmE2";
  const { value, deps } = setup({
    verify: () => Promise.resolve({ subscriberId: masked, subscriptionStatus: "REGISTERED" }),
  });
  await requestCode(session, value, { phone: "01712345678", ...consent }, deps);
  const status = await verifyCode(session, value, { code: "123456" }, deps);
  assert.equal(status.phone_hint, "678");
  assert.ok(!JSON.stringify(status).includes(masked));
});
