import { ApiError, meal, redact } from "../domain/contracts.ts";
import type { MealEstimate, Services } from "../domain/ports.ts";
import {
  buildEstimateReply,
  mealTextsPerDay,
  parseMealCommand,
  pendingMealMs,
  replies,
} from "../domain/sms_meal.ts";
import { cached } from "../infra/cache.ts";
import * as realStore from "../infra/sms_store.ts";
import { rpc, type Session } from "../infra/supabase.ts";

/** What logging a meal by text needs from the services. */
export type MealTextServices = Pick<Services, "ai" | "flags" | "sms">;

/** What these steps read and write, so a test can supply its own. */
export type MealTextDeps = {
  store: typeof realStore;
  now: () => Date;
  save: typeof saveMeal;
  estimate: typeof estimateText;
};
const defaults: MealTextDeps = {
  store: realStore,
  now: () => new Date(),
  save: saveMeal,
  estimate: estimateText,
};

async function saveMeal(admin: Session["admin"], uid: string, data: unknown) {
  await rpc(admin, "pw_meal_write", { p_user: uid, p_action: "confirm_meal", p_data: data });
}

/** The same estimate, cache and daily allowance as typing the meal in the app. */
function estimateText(
  admin: Session["admin"],
  uid: string,
  services: MealTextServices,
  text: string,
  language: "en" | "bn",
): Promise<MealEstimate> {
  // No user token is involved, so the admin client stands in for the person's own.
  const session = { uid, admin, client: admin } as Session;
  return cached(
    session,
    services.ai,
    "text",
    "analyze_text",
    JSON.stringify([language, text]),
    () => services.ai.analyzeText(text, language),
  );
}

/**
 * Answers one inbound text from a person who logs meals by text: estimates a
 * described meal and replies, or saves the waiting estimate on YES. Never throws
 * for the person's own mistakes; they get a reply instead. Texts from numbers
 * that are not linked, or that have not switched this on, are ignored without a
 * reply, because every reply is a paid message.
 */
export async function handleMealText(
  admin: Session["admin"],
  services: MealTextServices,
  subscriberId: string,
  message: string,
  deps = defaults,
) {
  const contact = await deps.store.getContactBySubscriber(admin, subscriberId);
  if (!contact || !contact.meal_log || !services.sms.available()) return;
  const { user_id: uid, language } = contact;
  const send = (text: string) => services.sms.send(contact.subscriber_id, text);
  const command = parseMealCommand(message);

  if (command.kind === "help") return void await send(replies.help(language));
  if (command.kind === "no") {
    await deps.store.deletePendingMeal(admin, uid);
    return void await send(replies.discarded(language));
  }
  if (command.kind === "yes") {
    const pending = await deps.store.takePendingMeal(admin, uid);
    const parsed = pending && new Date(pending.expires_at) > deps.now()
      ? meal.safeParse(pending.estimate)
      : null;
    if (!parsed?.success) return void await send(replies.nothing(language));
    await deps.save(admin, uid, parsed.data);
    const kcal = Math.round(
      parsed.data.items.reduce((sum, item) => sum + (item.calorie_low + item.calorie_high) / 2, 0),
    );
    return void await send(replies.saved(language, kcal));
  }

  const now = deps.now();
  const sent = await deps.store.mealRequestsSince(admin, uid, new Date(now.getTime() - 86_400_000));
  if (sent >= mealTextsPerDay) return void await send(replies.limit(language));
  // Counted before the estimate, so a failing service cannot be used to send without limit.
  await deps.store.logMealRequest(admin, uid);

  const text = redact(command.text);
  // A text is read in English when Bangla text analysis is not switched on.
  const analysed = language === "bn" && services.flags.banglaText ? "bn" : "en";
  let estimate: MealEstimate;
  try {
    estimate = await deps.estimate(admin, uid, services, text, analysed);
  } catch (error) {
    const code = error instanceof ApiError ? error.code : "";
    return void await send(code === "UNCLEAR_MEAL" ? replies.unclear(language) : replies.failed(language));
  }
  const saved = meal.safeParse({
    id: crypto.randomUUID(),
    source: "text",
    image_storage_path: null,
    confidence: estimate.confidence,
    assumptions: estimate.assumptions,
    model: estimate.model,
    user_edited: false,
    items: estimate.items,
  });
  if (!saved.success) return void await send(replies.failed(language));
  await deps.store.savePendingMeal(admin, uid, saved.data, new Date(now.getTime() + pendingMealMs));
  await send(buildEstimateReply(language, estimate));
}
