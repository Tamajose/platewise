import { handleMealText } from "../application/sms_meal.ts";
import { env, readFlags } from "../infra/config.ts";
import * as store from "../infra/sms_store.ts";
import { adminClient } from "../infra/supabase.ts";
import { createSmsHandler } from "../platewise/sms_handler.ts";
import { createSmsProvider, createSubscriptionProvider } from "../providers/applink.ts";
import { createAiProviders } from "../providers/registry.ts";

const subscriptions = createSubscriptionProvider(env);
const mealServices = { ai: createAiProviders(env), flags: readFlags(env), sms: createSmsProvider(env) };

Deno.serve(createSmsHandler({
  token: () => env("SMS_RECEIVE_TOKEN"),
  appId: () => env("APPLINK_APP_ID"),
  unregister: (subscriberId) => subscriptions.unregister(subscriberId),
  switchOff: (subscriberId) => store.switchOffBySubscriber(adminClient(), subscriberId),
  mealText: (subscriberId, message) => handleMealText(adminClient(), mealServices, subscriberId, message),
}));
