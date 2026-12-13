import assert from "node:assert/strict";
import type { MealEstimate } from "./ports.ts";
import { buildEstimateReply, maxMealText, parseMealCommand, replies } from "./sms_meal.ts";

const estimate = {
  items: [{ name: "Rice" }, { name: "Dal" }],
  calorie_low: 400,
  calorie_high: 520,
  representative_calories: 460,
} as unknown as MealEstimate;

Deno.test("YES and NO are read with or without the routing keyword", () => {
  assert.deepEqual(parseMealCommand("YES"), { kind: "yes" });
  assert.deepEqual(parseMealCommand("platewise yes"), { kind: "yes" });
  assert.deepEqual(parseMealCommand("PLATEWISE Y"), { kind: "yes" });
  assert.deepEqual(parseMealCommand(" no "), { kind: "no" });
  assert.deepEqual(parseMealCommand("platewise N"), { kind: "no" });
});

Deno.test("any other text is a meal, with the keyword removed", () => {
  assert.deepEqual(parseMealCommand("PLATEWISE 2 rotis and dal"), { kind: "meal", text: "2 rotis and dal" });
  assert.deepEqual(parseMealCommand("platewise: yes please rice"), { kind: "meal", text: "yes please rice" });
  assert.deepEqual(parseMealCommand("1 plate  biryani"), { kind: "meal", text: "1 plate biryani" });
});

Deno.test("a text with no meal asks for help, and a long one is cut", () => {
  assert.deepEqual(parseMealCommand("platewise"), { kind: "help" });
  assert.deepEqual(parseMealCommand("x"), { kind: "help" });
  const long = parseMealCommand("rice ".repeat(200));
  assert.equal(long.kind === "meal" && long.text.length, maxMealText);
});

Deno.test("the estimate reply shows the foods, the figure, the range and how to save", () => {
  assert.equal(
    buildEstimateReply("en", estimate),
    "PlateWise: Rice, Dal ~460 kcal (400-520). Reply PLATEWISE YES to 21213 to save it.",
  );
  assert.match(buildEstimateReply("bn", estimate), /৪৬০ ক্যালরি \(৪০০-৫২০\)/);
});

Deno.test("a long food list is shortened", () => {
  const long = {
    ...estimate,
    items: [{ name: "Chicken biryani with extra raita and salad" }],
  } as MealEstimate;
  assert.match(buildEstimateReply("en", long), /^PlateWise: Chicken biryani with extra raita and s\.\. ~/);
});

Deno.test("every reply names PlateWise and exists in both languages", () => {
  for (
    const make of [
      replies.nothing,
      replies.discarded,
      replies.limit,
      replies.unclear,
      replies.failed,
      replies.help,
    ]
  ) {
    assert.match(make("en"), /^PlateWise:/);
    assert.match(make("bn"), /^PlateWise:/);
    assert.notEqual(make("en"), make("bn"));
  }
  assert.match(replies.saved("en", 460), /460 kcal/);
  assert.match(replies.saved("bn", 460), /৪৬০/);
});
