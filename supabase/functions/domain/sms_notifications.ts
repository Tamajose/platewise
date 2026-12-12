import type { Language } from "./ports.ts";

/** The wording of the consent the person agrees to. Change it when the wording changes. */
export const consentVersion = "2026-12-01";

export type MealLine = { names: string[]; kcal: number };
export type Kind = "summary" | "water";

/**
 * Reads a Bangladeshi mobile number in the forms people type it and returns the
 * international digits without a plus, such as 8801712345678, or null when it is
 * not a mobile number.
 */
export function normalizePhone(input: string): string | null {
  const digits = input.trim().replace(/[\s()-]/g, "").replace(/^\+/, "").replace(/^tel:/, "");
  const match = /^(?:880|0)?(1[3-9]\d{8})$/.exec(digits);
  return match ? "880" + match[1] : null;
}

/**
 * The last three digits of a number the person typed, for showing which phone is
 * verified. Never taken from the carrier's subscriber id, which may be masked.
 */
export function phoneHint(phone: string): string | null {
  const digits = phone.replace(/\D/g, "");
  return digits.length >= 8 ? digits.slice(-3) : null;
}

/** Reads "HH:MM" and returns "HH:MM:00" for the database, or null when it is not a time. */
export function parseClock(value: string | undefined): string | null {
  const match = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec((value ?? "").trim());
  return match ? `${match[1].padStart(2, "0")}:${match[2]}:00` : null;
}

const bangla = ["০", "১", "২", "৩", "৪", "৫", "৬", "৭", "৮", "৯"];

/** A whole number with thousands separators, in Bangla digits for Bangla. */
export function count(value: number, language: Language): string {
  const text = Math.round(value).toLocaleString("en-US");
  return language === "bn" ? text.replace(/\d/g, (digit) => bangla[Number(digit)]) : text;
}

const maxMeals = 5;
const maxName = 20;

/** A meal's foods as one short label. */
function label(meal: MealLine): string {
  const joined = meal.names.join(", ").trim() || "Meal";
  return joined.length > maxName ? joined.slice(0, maxName - 2).trimEnd() + ".." : joined;
}

const stop = {
  en: "Send STOP platewise to 21213 to opt out.",
  bn: "বন্ধ করতে 21213 নম্বরে STOP platewise পাঠান।",
};

/**
 * The end-of-day message: each meal with its calories, then the total. Only the
 * largest few meals are listed, because a long text costs more to send, and the
 * total always counts every meal.
 */
export function buildSummary(
  language: Language,
  meals: readonly MealLine[],
  target: number | null,
): string {
  if (meals.length === 0) {
    return language === "bn"
      ? `PlateWise: আজ কোনো খাবার লগ করা হয়নি। ${stop.bn}`
      : `PlateWise: No meals logged today. ${stop.en}`;
  }
  const total = meals.reduce((sum, meal) => sum + meal.kcal, 0);
  const shown = meals.length <= maxMeals
    ? meals
    : [...meals].sort((a, b) => b.kcal - a.kcal).slice(0, maxMeals);
  const lines = shown.map((meal) => `${label(meal)} ${count(meal.kcal, language)}`);
  const hidden = meals.length - shown.length;
  if (hidden > 0) {
    lines.push(language === "bn" ? `আরও ${count(hidden, language)}টি` : `+${hidden} more`);
  }
  if (language === "bn") {
    const goal = target ? ` (লক্ষ্য ${count(target, language)})` : "";
    return [
      "PlateWise আজ:",
      ...lines,
      `মোট ${count(total, language)} ক্যালরি${goal}`,
      stop.bn,
    ].join("\n");
  }
  const goal = target ? ` (target ${count(target, language)})` : "";
  return [
    "PlateWise today:",
    ...lines,
    `Total ${count(total, language)} kcal${goal}`,
    stop.en,
  ].join("\n");
}

/** The evening reminder, which says how much water was logged against the goal. */
export function buildWaterReminder(language: Language, waterMl: number, goalMl: number): string {
  return language === "bn"
    ? `PlateWise: আজ ${count(waterMl, language)} মি.লি. পানি পান করেছেন, লক্ষ্য ${
      count(goalMl, language)
    } মি.লি.। এক গ্লাস পানি পান করুন! ${stop.bn}`
    : `PlateWise: ${count(waterMl, language)} of ${
      count(goalMl, language)
    } ml water today. Time for a drink! ${stop.en}`;
}

/** True when a water total is below half of the goal, which is when a reminder is due. */
export function waterIsLow(waterMl: number, goalMl: number): boolean {
  return waterMl * 2 < goalMl;
}
