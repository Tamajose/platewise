import { count } from "./sms_notifications.ts";
import type { Language, MealEstimate } from "./ports.ts";

/** Meal texts one person may send in a day. Each one is an AI estimate and two paid messages. */
export const mealTextsPerDay = 5;
/** How long an estimate waits for a YES. */
export const pendingMealMs = 30 * 60_000;
/** The longest meal description read from a text. Longer ones are cut. */
export const maxMealText = 300;

/** What a text from a person who logs meals by text is asking for. */
export type MealCommand =
  | { kind: "yes" }
  | { kind: "no" }
  | { kind: "help" }
  | { kind: "meal"; text: string };

/**
 * Reads a text. The routing keyword is dropped when present, so `PLATEWISE YES`
 * and `YES` mean the same. Anything other than YES or NO is a meal to estimate.
 */
export function parseMealCommand(message: string): MealCommand {
  const text = message.trim().replace(/\s+/g, " ").replace(/^platewise\b[\s:,.-]*/i, "");
  const word = text.toUpperCase().replace(/[^A-Z]/g, "");
  if (text.length <= 3 && (word === "YES" || word === "Y")) return { kind: "yes" };
  if (text.length <= 3 && (word === "NO" || word === "N")) return { kind: "no" };
  if (text.length < 2) return { kind: "help" };
  return { kind: "meal", text: text.slice(0, maxMealText) };
}

const maxNames = 40;

function names(estimate: MealEstimate): string {
  const joined = estimate.items.map((item) => item.name).join(", ").trim() || "Meal";
  return joined.length > maxNames ? joined.slice(0, maxNames - 2).trimEnd() + ".." : joined;
}

const keyword = "PLATEWISE YES";
const shortcode = "21213";

/** The reply that carries an estimate and asks for a YES to save it. */
export function buildEstimateReply(language: Language, estimate: MealEstimate): string {
  const mid = count(estimate.representative_calories, language);
  const low = count(estimate.calorie_low, language);
  const high = count(estimate.calorie_high, language);
  return language === "bn"
    ? `PlateWise: ${
      names(estimate)
    } প্রায় ${mid} ক্যালরি (${low}-${high})। সংরক্ষণ করতে ${shortcode} নম্বরে ${keyword} পাঠান।`
    : `PlateWise: ${
      names(estimate)
    } ~${mid} kcal (${low}-${high}). Reply ${keyword} to ${shortcode} to save it.`;
}

export const replies = {
  saved: (language: Language, kcal: number) =>
    language === "bn"
      ? `PlateWise: সংরক্ষিত হয়েছে। আজকের হিসাবে ${count(kcal, language)} ক্যালরি যোগ হলো।`
      : `PlateWise: Saved. ${count(kcal, language)} kcal added to today.`,
  nothing: (language: Language) =>
    language === "bn"
      ? "PlateWise: সংরক্ষণের মতো কিছু নেই। খাবারের বিবরণ সহ 21213 নম্বরে PLATEWISE লিখে পাঠান।"
      : "PlateWise: Nothing to save. Text PLATEWISE and what you ate to 21213 to get an estimate.",
  discarded: (language: Language) =>
    language === "bn" ? "PlateWise: সংরক্ষণ করা হয়নি।" : "PlateWise: Not saved.",
  limit: (language: Language) =>
    language === "bn"
      ? `PlateWise: আজকের ${count(mealTextsPerDay, language)}টি খাবারের বার্তা শেষ। বাকিগুলো অ্যাপে লগ করুন।`
      : `PlateWise: You have used today's ${mealTextsPerDay} meal texts. Log more in the app.`,
  unclear: (language: Language) =>
    language === "bn"
      ? "PlateWise: খাবারটি বোঝা গেল না। পরিমাণ সহ লিখুন, যেমন: ২টি রুটি ও ১ বাটি ডাল।"
      : "PlateWise: I could not tell what you ate. Add portions, like 2 rotis and 1 bowl dal.",
  failed: (language: Language) =>
    language === "bn"
      ? "PlateWise: এখন হিসাব করা গেল না। পরে চেষ্টা করুন বা অ্যাপ ব্যবহার করুন।"
      : "PlateWise: Could not estimate that right now. Try later or use the app.",
  help: (language: Language) =>
    language === "bn"
      ? "PlateWise: কী খেয়েছেন লিখে পাঠান, 21213 নম্বরে যেমন: PLATEWISE 2 রুটি ও ডাল। আমি ক্যালরির হিসাব পাঠাব।"
      : "PlateWise: Text PLATEWISE and what you ate, like PLATEWISE 2 rotis and dal, to 21213 for a calorie estimate.",
};
