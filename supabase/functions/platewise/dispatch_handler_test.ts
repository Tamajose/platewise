import assert from "node:assert/strict";
import { ApiError } from "../domain/contracts.ts";
import type { Candidate } from "../infra/sms_store.ts";
import { createDispatchHandler, type DispatchServices } from "./dispatch_handler.ts";

const secret = "dispatch-secret-with-24-chars";

function person(overrides: Partial<Candidate> = {}): Candidate {
  return {
    user_id: "u1",
    subscriber_id: "tel:8801712345678",
    language: "en",
    local_day: "2026-12-01",
    calorie_target: 2000,
    water_goal_ml: 2000,
    water_ml: 500,
    meals: [{ names: ["Rice"], kcal: 600 }],
    burned_kcal: 450,
    burn_target: 500,
    ...overrides,
  };
}

function setup(people: Candidate[], options: { fail?: string; claimed?: string[]; sent?: number } = {}) {
  const sentMessages: { to: string; text: string }[] = [];
  const finished: { uid: string; kind: string; status: string; code?: string }[] = [];
  const asked: Record<string, unknown>[] = [];
  const claims = new Set(options.claimed ?? []);
  const services: DispatchServices = {
    secret: () => secret,
    now: () => new Date("2026-12-01T17:30:00Z"),
    settings: () => ({ summary: "23:30:00", water: "18:30:00", windowMinutes: 30, dailyLimit: 3 }),
    sms: {
      available: () => true,
      send: (to, text) => {
        if (options.fail) return Promise.reject(new ApiError(options.fail, "no", 400));
        sentMessages.push({ to, text });
        return Promise.resolve({ requestId: "r" + sentMessages.length });
      },
    },
    store: {
      candidates: (args) => {
        asked.push(args);
        return Promise.resolve(people);
      },
      claim: (uid, kind, day) => {
        const key = `${uid}|${kind}|${day}`;
        if (claims.has(key)) return Promise.resolve(false);
        claims.add(key);
        return Promise.resolve(true);
      },
      finish: (uid, kind, _day, result) => {
        finished.push({ uid, kind, status: result.status, code: result.errorCode });
        return Promise.resolve();
      },
      sentInLastDay: () => Promise.resolve(options.sent ?? 0),
    },
  };
  return { services, sentMessages, finished, asked };
}

const call = (services: DispatchServices, body?: unknown, key: string | null = secret) =>
  createDispatchHandler(services)(
    new Request("https://example.test/functions/v1/sms-dispatch", {
      method: "POST",
      headers: key ? { "x-platewise-cleanup": key } : {},
      body: body === undefined ? undefined : JSON.stringify(body),
    }),
  );

Deno.test("a call without the secret is refused", async () => {
  const { services, sentMessages } = setup([person()]);
  assert.equal((await call(services, undefined, null)).status, 401);
  assert.equal((await call(services, undefined, "wrong")).status, 401);
  assert.equal(sentMessages.length, 0);
});

Deno.test("with no secret configured the endpoint is off", async () => {
  const { services } = setup([]);
  assert.equal((await call({ ...services, secret: () => undefined })).status, 503);
});

Deno.test("due people get their message, once", async () => {
  const { services, sentMessages, finished } = setup([person()]);
  const body = await (await call(services, { kind: "summary" })).json();
  assert.equal(body.result.summary.sent, 1);
  assert.equal(sentMessages[0].to, "tel:8801712345678");
  assert.ok(sentMessages[0].text.includes("Total Intake 600 kcal (target 2000)"));
  assert.ok(sentMessages[0].text.includes("Calories Burned 450 kcal (target 500)"));
  assert.deepEqual(finished, [{ uid: "u1", kind: "summary", status: "sent", code: undefined }]);
  // The same day is already reserved, so a second run sends nothing.
  const again = await (await call(services, { kind: "summary" })).json();
  assert.equal(again.result.summary.sent, 0);
  assert.equal(again.result.summary.skipped, 1);
  assert.equal(sentMessages.length, 1);
});

Deno.test("both kinds run when none is asked for, each with its own time", async () => {
  const { services, asked } = setup([]);
  await call(services);
  assert.deepEqual(asked.map((a) => [a.kind, a.time, a.windowMinutes]), [
    ["summary", "23:30:00", 30],
    ["water", "18:30:00", 30],
  ]);
});

Deno.test("the water reminder says how much was logged", async () => {
  const { services, sentMessages } = setup([person({ water_ml: 600 })]);
  await call(services, { kind: "water" });
  assert.equal(
    sentMessages[0].text,
    "PlateWise: 600 of 2,000 ml water today. Time for a drink! Send STOP platewise to 21213 to opt out.",
  );
});

Deno.test("a person's language picks the wording", async () => {
  const { services, sentMessages } = setup([person({ language: "bn", meals: [] })]);
  await call(services, { kind: "summary" });
  assert.ok(sentMessages[0].text.includes("গ্রহণ ০/২০০০"));
});

Deno.test("a failed send is recorded and does not stop the others", async () => {
  const { services, finished } = setup([person(), person({ user_id: "u2" })], { fail: "E1343" });
  const body = await (await call(services, { kind: "summary" })).json();
  assert.equal(body.result.summary.failed, 2);
  assert.deepEqual(finished.map((f) => [f.uid, f.status, f.code]), [
    ["u1", "failed", "E1343"],
    ["u2", "failed", "E1343"],
  ]);
});

Deno.test("the daily limit stops sending", async () => {
  const people = ["a", "b", "c", "d"].map((user_id) => person({ user_id }));
  const { services, sentMessages } = setup(people, { sent: 1 });
  const body = await (await call(services, { kind: "summary" })).json();
  assert.equal(sentMessages.length, 2);
  assert.equal(body.result.summary.limited, true);
  assert.equal(body.result.summary.skipped, 2);
});

Deno.test("a forced send needs one user and then ignores reservations", async () => {
  const { services, sentMessages, finished, asked } = setup([person()], {
    claimed: ["u1|summary|2026-12-01"],
  });
  assert.equal((await call(services, { kind: "summary", force: true })).status, 400);
  const response = await call(services, { kind: "summary", force: true, user: "u1" });
  assert.equal(response.status, 200);
  assert.equal(sentMessages.length, 1);
  assert.equal(finished.length, 0);
  assert.equal(asked.at(-1)?.force, true);
  assert.equal(asked.at(-1)?.user, "u1");
});

Deno.test("the reply never holds a phone number or message text", async () => {
  const { services } = setup([person()]);
  const text = await (await call(services, { kind: "summary" })).text();
  assert.ok(!text.includes("880"));
  assert.ok(!text.includes("Rice"));
});

Deno.test("an unreadable body is refused", async () => {
  const { services } = setup([]);
  const response = await createDispatchHandler(services)(
    new Request("https://example.test/x", {
      method: "POST",
      headers: { "x-platewise-cleanup": secret },
      body: "not json",
    }),
  );
  assert.equal(response.status, 400);
});

Deno.test("a daily limit of zero means no limit", async () => {
  const people = ["a", "b", "c", "d"].map((user_id) => person({ user_id }));
  const { services, sentMessages } = setup(people, { sent: 1000 });
  const open = { ...services, settings: () => ({ ...services.settings(), dailyLimit: 0 }) };
  const body = await (await call(open, { kind: "summary" })).json();
  assert.equal(sentMessages.length, 4);
  assert.equal(body.result.summary.limited, false);
  assert.equal(body.result.summary.skipped, 0);
});
