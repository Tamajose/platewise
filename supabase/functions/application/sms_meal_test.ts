import assert from "node:assert/strict";
import { ApiError } from "../domain/contracts.ts";
import type { MealEstimate } from "../domain/ports.ts";
import type { PendingMeal, SmsContact } from "../infra/sms_store.ts";
import type { Session } from "../infra/supabase.ts";
import { handleMealText, type MealTextDeps, type MealTextServices } from "./sms_meal.ts";

const now = new Date("2026-12-13T10:00:00Z");

const item = {
  name: "Rice",
  quantity: 1,
  unit: "bowl",
  estimated_grams: null,
  calorie_low: 200,
  calorie_high: 260,
  protein_g: null,
  carbohydrate_g: null,
  fat_g: null,
  fiber_g: null,
  sodium_mg: null,
  normalized_food_reference: null,
  nutrient_source: "unavailable",
  provenance: "model",
};
const estimate = {
  items: [item],
  confidence: "medium",
  assumptions: [],
  question: null,
  calorie_low: 200,
  calorie_high: 260,
  representative_calories: 230,
  model: "test",
} as unknown as MealEstimate;

function setup(options: { meal_log?: boolean; known?: boolean; sent?: number; fail?: string } = {}) {
  const state = {
    pending: null as PendingMeal | null,
    requests: options.sent ?? 0,
    texts: [] as string[],
    saved: [] as unknown[],
    analysed: [] as string[],
  };
  const contact = options.known === false ? null : {
    user_id: "u1",
    subscriber_id: "tel:masked",
    phone_hint: "376",
    daily_summary: false,
    water_reminder: false,
    meal_log: options.meal_log ?? true,
    language: "en" as const,
  } satisfies SmsContact & { language: "en" };
  const store = {
    getContactBySubscriber: () => Promise.resolve(contact),
    mealRequestsSince: () => Promise.resolve(state.requests),
    logMealRequest: () => {
      state.requests++;
      return Promise.resolve();
    },
    savePendingMeal: (_a: unknown, uid: string, data: unknown, expires: Date) => {
      state.pending = { user_id: uid, estimate: data, expires_at: expires.toISOString() };
      return Promise.resolve();
    },
    takePendingMeal: () => {
      const taken = state.pending;
      state.pending = null;
      return Promise.resolve(taken);
    },
    deletePendingMeal: () => {
      state.pending = null;
      return Promise.resolve();
    },
  };
  const services = {
    ai: {} as MealTextServices["ai"],
    flags: { banglaText: false, banglaSpeech: false },
    sms: {
      available: () => true,
      send: (_id: string, text: string) => {
        state.texts.push(text);
        return Promise.resolve({ requestId: "r" });
      },
    },
  } as MealTextServices;
  const deps: MealTextDeps = {
    store: store as unknown as MealTextDeps["store"],
    now: () => now,
    save: (_a, _u, data) => {
      state.saved.push(data);
      return Promise.resolve();
    },
    estimate: (_a, _u, _s, text) => {
      state.analysed.push(text);
      return options.fail ? Promise.reject(new ApiError(options.fail, "no", 422)) : Promise.resolve(estimate);
    },
  };
  const send = (message: string) =>
    handleMealText({} as Session["admin"], services, "tel:masked", message, deps);
  return { state, send };
}

Deno.test("a meal text gets an estimate and waits for a YES", async () => {
  const { state, send } = setup();
  await send("PLATEWISE 1 bowl rice");
  assert.deepEqual(state.analysed, ["1 bowl rice"]);
  assert.equal(state.texts.length, 1);
  assert.match(state.texts[0], /~230 kcal \(200-260\).*PLATEWISE YES to 21213/);
  assert.equal(state.saved.length, 0);
  assert.equal(state.requests, 1);
  assert.ok(state.pending);
});

Deno.test("YES saves the estimate once and replies", async () => {
  const { state, send } = setup();
  await send("PLATEWISE 1 bowl rice");
  await send("PLATEWISE YES");
  assert.equal(state.saved.length, 1);
  assert.equal((state.saved[0] as { source: string }).source, "text");
  assert.match(state.texts[1], /Saved. 230 kcal/);
  await send("PLATEWISE YES");
  assert.equal(state.saved.length, 1);
  assert.match(state.texts[2], /Nothing to save/);
});

Deno.test("a YES after the estimate expired saves nothing", async () => {
  const { state, send } = setup();
  await send("rice");
  state.pending = { ...state.pending!, expires_at: new Date(now.getTime() - 1000).toISOString() };
  await send("YES");
  assert.equal(state.saved.length, 0);
  assert.match(state.texts[1], /Nothing to save/);
});

Deno.test("NO throws the estimate away", async () => {
  const { state, send } = setup();
  await send("rice");
  await send("NO");
  assert.equal(state.pending, null);
  assert.match(state.texts[1], /Not saved/);
});

Deno.test("the sixth meal text of the day gets the limit reply and no estimate", async () => {
  const { state, send } = setup({ sent: 5 });
  await send("rice");
  assert.deepEqual(state.analysed, []);
  assert.match(state.texts[0], /used today's 5 meal texts/);
  assert.equal(state.requests, 5);
});

Deno.test("texts from unknown numbers or people who have not switched it on get no reply", async () => {
  for (const options of [{ known: false }, { meal_log: false }]) {
    const { state, send } = setup(options);
    await send("rice");
    assert.deepEqual(state.texts, []);
    assert.deepEqual(state.analysed, []);
  }
});

Deno.test("an unclear meal and a failing service each get a clear reply", async () => {
  const unclear = setup({ fail: "UNCLEAR_MEAL" });
  await unclear.send("something");
  assert.match(unclear.state.texts[0], /Add portions/);
  assert.equal(unclear.state.pending, null);
  const failing = setup({ fail: "RATE_LIMIT" });
  await failing.send("something");
  assert.match(failing.state.texts[0], /Could not estimate/);
});

Deno.test("a text with no meal gets the help reply without using the allowance", async () => {
  const { state, send } = setup();
  await send("platewise");
  assert.match(state.texts[0], /Text PLATEWISE and what you ate.*to 21213/);
  assert.equal(state.requests, 0);
  assert.deepEqual(state.analysed, []);
});
