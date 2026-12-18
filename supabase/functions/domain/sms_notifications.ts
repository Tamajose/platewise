import type { Language } from "./ports.ts";

/** The wording of the consent the person agrees to. Change it when the wording changes. */
export const consentVersion = "2026-12-01";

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

const stop = {
  en: "Send STOP platewise to 21213 to opt out.",
  bn: "বন্ধ করতে 21213 নম্বরে STOP platewise পাঠান।",
};

/** What one day's message reports: calories eaten and burned, each with its target if there is one. */
export type DaySummary = {
  intake: number;
  intakeTarget: number | null;
  burned: number;
  burnTarget: number | null;
};

/** A whole number with no separators, in Bangla digits for Bangla. Texts are short, so no commas. */
function plain(value: number, language: Language): string {
  const text = String(Math.round(value));
  return language === "bn" ? text.replace(/\d/g, (digit) => bangla[Number(digit)]) : text;
}

/**
 * The end-of-day message: calories eaten and burned against their targets. It is
 * written to fit one text part, which holds 160 characters in English and only
 * 70 in Bangla, and it still fits at four-digit amounts. In Bangla each line
 * reads eaten/target or burned/target.
 */
export function buildSummary(language: Language, day: DaySummary): string {
  if (language === "bn") {
    const line = (name: string, amount: number, target: number | null) =>
      `${name} ${plain(amount, language)}` + (target ? `/${plain(target, language)}` : "");
    return [
      "PlateWise ক্যাল:",
      line("গ্রহণ", day.intake, day.intakeTarget),
      line("খরচ", day.burned, day.burnTarget),
      "STOP platewise to 21213",
    ].join("\n");
  }
  const line = (name: string, amount: number, target: number | null) =>
    `${name} ${plain(amount, language)} kcal` + (target ? ` (target ${plain(target, language)})` : "");
  return [
    "PlateWise today:",
    line("Total Intake", day.intake, day.intakeTarget),
    line("Calories Burned", day.burned, day.burnTarget),
    "See the app for details.",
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
