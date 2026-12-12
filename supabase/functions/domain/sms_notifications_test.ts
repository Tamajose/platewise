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

Deno.test("the summary lists meals and a total that counts every meal", () => {
  const text = buildSummary("en", [
    { names: ["Rice", "Chicken curry"], kcal: 640 },
    { names: ["Banana"], kcal: 105 },
  ], 2100);
  assert.equal(
    text,
    "PlateWise today:\nRice, Chicken curry 640\nBanana 105\nTotal 745 kcal (target 2,100)\nSend STOP platewise to 21213 to opt out.",
  );
});

Deno.test("a long day shows the largest meals and still totals all of them", () => {
  const meals = Array.from({ length: 8 }, (_, i) => ({ names: ["Meal " + i], kcal: 100 + i }));
  const text = buildSummary("en", meals, null);
  assert.equal(text.split("\n").filter((line) => /^Meal \d \d+$/.test(line)).length, 5);
  assert.ok(text.includes("+3 more"));
  assert.ok(text.includes("Total 828 kcal\n"));
  assert.ok(!text.includes("target"));
  assert.ok(text.includes("Meal 7 107"));
  assert.ok(!text.includes("Meal 0 100"));
});

Deno.test("long food names are shortened", () => {
  const text = buildSummary("en", [{ names: ["Grilled chicken with roasted vegetables"], kcal: 500 }], null);
  assert.ok(text.includes("Grilled chicken wi.. 500"), text);
});

Deno.test("a day with no meals says so", () => {
  assert.equal(
    buildSummary("en", [], 2000),
    "PlateWise: No meals logged today. Send STOP platewise to 21213 to opt out.",
  );
  assert.ok(buildSummary("bn", [], 2000).includes("আজ কোনো খাবার লগ করা হয়নি"));
});

Deno.test("the Bangla summary uses Bangla digits and words", () => {
  const text = buildSummary("bn", [{ names: ["ভাত"], kcal: 640 }], 2100);
  assert.ok(text.includes("ভাত ৬৪০"));
  assert.ok(text.includes("মোট ৬৪০ ক্যালরি (লক্ষ্য ২,১০০)"));
  // The shortcode stays in Latin digits, because it is typed as written.
  assert.ok(!/[0-9]/.test(text.replace(/STOP platewise|21213|PlateWise/g, "")));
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
