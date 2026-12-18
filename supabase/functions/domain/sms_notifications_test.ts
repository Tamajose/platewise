import assert from "node:assert/strict";
import {
  buildSummary,
  buildWaterReminder,
  count,
  normalizePhone,
  parseClock,
  phoneHint,
  waterIsLow,
} from "./sms_notifications.ts";

Deno.test("phone numbers are read in the forms people type them", () => {
  for (
    const form of ["01712345678", "+8801712345678", "8801712345678", "tel:8801712345678", "017 1234-5678"]
  ) {
    assert.equal(normalizePhone(form), "8801712345678", form);
  }
  for (const bad of ["", "12345", "0212345678", "01212345678", "+4412345678901", "017123456789"]) {
    assert.equal(normalizePhone(bad), null, bad);
  }
});

Deno.test("only the last digits of a number are shown", () => {
  assert.equal(phoneHint("8801712345678"), "678");
  assert.equal(phoneHint("12"), null);
});

Deno.test("a clock time is read or refused", () => {
  assert.equal(parseClock("23:30"), "23:30:00");
  assert.equal(parseClock("6:05"), "06:05:00");
  assert.equal(parseClock("24:00"), null);
  assert.equal(parseClock("noon"), null);
  assert.equal(parseClock(undefined), null);
});

Deno.test("numbers use separators, and Bangla digits in Bangla", () => {
  assert.equal(count(2100, "en"), "2,100");
  assert.equal(count(2100, "bn"), "২,১০০");
});

const day = { intake: 1950, intakeTarget: 2000, burned: 450, burnTarget: 500 };
const biggest = { intake: 9999, intakeTarget: 5000, burned: 5000, burnTarget: 5000 };

Deno.test("the summary gives intake and burn against their targets", () => {
  assert.equal(
    buildSummary("en", day),
    "PlateWise today:\nTotal Intake 1950 kcal (target 2000)\nCalories Burned 450 kcal (target 500)\nSee the app for details.\nSend STOP platewise to 21213 to opt out.",
  );
});

Deno.test("a target that is not set is left out, and a quiet day still reports", () => {
  const text = buildSummary("en", { intake: 0, intakeTarget: null, burned: 0, burnTarget: null });
  assert.ok(text.includes("Total Intake 0 kcal\n"), text);
  assert.ok(text.includes("Calories Burned 0 kcal\n"), text);
  assert.ok(!text.includes("target"));
});

Deno.test("the English summary fits one text part of 160 characters", () => {
  assert.ok(buildSummary("en", day).length <= 160);
  assert.ok(buildSummary("en", biggest).length <= 160, String(buildSummary("en", biggest).length));
});

Deno.test("the Bangla summary uses Bangla digits and fits one part of 70 characters", () => {
  const text = buildSummary("bn", day);
  assert.equal(
    text,
    "PlateWise ক্যাল:\nগ্রহণ ১৯৫০/২০০০\nখরচ ৪৫০/৫০০\nSTOP platewise to 21213",
  );
  assert.ok([...buildSummary("bn", biggest)].length <= 70);
  // The opt-out command stays in Latin letters and digits, because it is typed as written.
  assert.ok(!/[0-9]/.test(text.replace(/STOP platewise to 21213/, "")));
});

Deno.test("the water reminder gives the amount against the goal", () => {
  assert.equal(
    buildWaterReminder("en", 600, 2000),
    "PlateWise: 600 of 2,000 ml water today. Time for a drink! Send STOP platewise to 21213 to opt out.",
  );
  assert.ok(buildWaterReminder("bn", 600, 2000).includes("৬০০ মি.লি."));
});

Deno.test("water is low only below half of the goal", () => {
  assert.equal(waterIsLow(999, 2000), true);
  assert.equal(waterIsLow(1000, 2000), false);
  assert.equal(waterIsLow(0, 2000), true);
});
