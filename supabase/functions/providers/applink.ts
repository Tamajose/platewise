import { ApiError } from "../domain/contracts.ts";
import type { PhoneProvider, SmsProvider, SubscriptionProvider } from "../domain/ports.ts";

type Get = (name: string) => string | undefined;

/** Applink answers failures with HTTP 200 and a statusCode, so the body decides. */
const timeoutMs = 15_000;
const defaultBaseUrl = "https://api.applink.com.bd";

type Config = {
  appId: string;
  password: string;
  baseUrl: string;
  relayToken?: string;
};

type Reply = Record<string, unknown> & { statusCode?: unknown; statusDetail?: unknown };

function readConfig(get: Get): Config | null {
  const appId = get("APPLINK_APP_ID")?.trim();
  const password = get("APPLINK_PASSWORD")?.trim();
  if (!appId || !password) return null;
  const baseUrl = (get("APPLINK_BASE_URL")?.trim() || defaultBaseUrl).replace(/\/+$/, "");
  const relayToken = get("APPLINK_RELAY_TOKEN")?.trim() || undefined;
  return { appId, password, baseUrl, relayToken };
}

/** Configuration codes mean the integration is down; rate limits are transient. */
function statusFor(code: string): number {
  if (code === "E1318" || code === "E1319") return 429;
  if (code === "E1303" || code === "E1309" || code === "E1313") return 503;
  return 400;
}

const transient = (code: string) => code === "E1318" || code === "E1319";

/** One place turns a number into the tel: address Applink expects. */
function subscriberAddress(value: string): string {
  const compact = value.trim().replace(/[\s()-]/g, "");
  if (!compact) throw new ApiError("INVALID_SUBSCRIBER", "Enter a mobile number.", 400);
  return compact.startsWith("tel:") ? compact : `tel:${compact.replace(/^\+/, "")}`;
}

const stringField = (reply: Reply, key: string) => typeof reply[key] === "string" ? reply[key] as string : "";

async function post(
  config: Config,
  path: string,
  body: Record<string, unknown>,
  network: typeof fetch,
  timeout: number,
): Promise<Reply> {
  const headers: Record<string, string> = { "Content-Type": "application/json;charset=utf-8" };
  if (config.relayToken) headers["X-Relay-Token"] = config.relayToken;
  let response: Response;
  try {
    response = await network(`${config.baseUrl}${path}`, {
      method: "POST",
      headers,
      body: JSON.stringify({ applicationId: config.appId, password: config.password, ...body }),
      signal: AbortSignal.timeout(timeout),
    });
  } catch (error) {
    // Only the error's name is logged: no address, body or credential.
    console.error("applink_unreachable", path, error instanceof Error ? error.name : "unknown");
    throw new ApiError("APPLINK_UNAVAILABLE", "Applink could not be reached. Try again.", 502, true);
  }
  let reply: Reply;
  let text = "";
  try {
    text = await response.text();
    reply = JSON.parse(text) as Reply;
  } catch {
    // The start of the carrier's own reply says what went wrong. Our request is never logged.
    console.error("applink_unreadable", path, response.status, text.slice(0, 120).replace(/\s+/g, " "));
    if (response.status === 403) {
      throw new ApiError(
        "APPLINK_UNAVAILABLE",
        "The Applink relay rejected the request. Check APPLINK_RELAY_TOKEN.",
        503,
      );
    }
    throw new ApiError("APPLINK_UNAVAILABLE", "Applink returned an unreadable reply.", 502, true);
  }
  const code = typeof reply.statusCode === "string" ? reply.statusCode : "";
  if (code !== "S1000") {
    console.error("applink_refused", path, code, stringField(reply, "statusDetail").slice(0, 120));
    const detail = stringField(reply, "statusDetail").slice(0, 200) ||
      "Applink request failed. Try again.";
    throw new ApiError(code || "APPLINK_UNAVAILABLE", detail, statusFor(code), transient(code));
  }
  return reply;
}

/**
 * Phone verification through Banglalink's Applink OTP service.
 *
 * Point `APPLINK_BASE_URL` at Applink directly, or at the static-IP relay; when
 * it is the relay, `APPLINK_RELAY_TOKEN` is sent as `X-Relay-Token`. Success is
 * `statusCode === "S1000"` even though failures also arrive with HTTP 200.
 */
export function createPhoneProvider(
  get: Get,
  network: typeof fetch = fetch,
  timeout = timeoutMs,
): PhoneProvider {
  const config = readConfig(get);
  const unavailable = () =>
    Promise.reject(
      new ApiError("PHONE_UNAVAILABLE", "Phone verification is unavailable here.", 503),
    );
  return {
    available: () => config !== null,
    async requestOtp(subscriberId) {
      if (!config) return unavailable();
      const reply = await post(
        config,
        "/otp/request",
        { subscriberId: subscriberAddress(subscriberId) },
        network,
        timeout,
      );
      const referenceNo = stringField(reply, "referenceNo");
      if (!referenceNo) {
        throw new ApiError("INVALID_RESPONSE", "Phone verification did not return a reference.", 502);
      }
      return { referenceNo };
    },
    async verifyOtp(referenceNo, otp) {
      if (!config) return unavailable();
      const reply = await post(config, "/otp/verify", { referenceNo, otp }, network, timeout);
      const subscriberId = stringField(reply, "subscriberId");
      if (!subscriberId) {
        throw new ApiError("INVALID_RESPONSE", "Phone verification did not return a subscriber.", 502);
      }
      return { subscriberId, subscriptionStatus: stringField(reply, "subscriptionStatus") };
    },
  };
}

/**
 * Subscription changes through Applink. Unregister posts action "0" to
 * `/subscription/send`; the desired state is UNREGISTERED whether or not the
 * subscriber was registered before, so a repeat is still success.
 */
export function createSubscriptionProvider(
  get: Get,
  network: typeof fetch = fetch,
  timeout = timeoutMs,
): SubscriptionProvider {
  const config = readConfig(get);
  const unavailable = () =>
    Promise.reject(
      new ApiError("SUBSCRIPTION_UNAVAILABLE", "Subscription changes are unavailable here.", 503),
    );
  return {
    available: () => config !== null,
    async unregister(subscriberId) {
      if (!config) return unavailable();
      const reply = await post(
        config,
        "/subscription/send",
        { subscriberId: subscriberAddress(subscriberId), action: "0" },
        network,
        timeout,
      );
      return { subscriptionStatus: stringField(reply, "subscriptionStatus") };
    },
  };
}

/**
 * Text messages through Applink's SMS service. `APPLINK_SMS_SOURCE` is the
 * provisioned sender alias the messages come from. It is optional: left out,
 * the platform uses the application's default sender. A send is accepted only
 * when the whole request and the one destination both answer S1000.
 */
export function createSmsProvider(
  get: Get,
  network: typeof fetch = fetch,
  timeout = timeoutMs,
): SmsProvider {
  const config = readConfig(get);
  const source = get("APPLINK_SMS_SOURCE")?.trim();
  const unavailable = () =>
    Promise.reject(new ApiError("SMS_UNAVAILABLE", "Text messages are unavailable here.", 503));
  return {
    available: () => config !== null,
    async send(subscriberId, message) {
      if (!config) return unavailable();
      const reply = await post(
        config,
        "/sms/send",
        {
          version: "1.0",
          message,
          destinationAddresses: [subscriberAddress(subscriberId)],
          ...(source ? { sourceAddress: source } : {}),
          deliveryStatusRequest: "0",
        },
        network,
        timeout,
      );
      const destinations = Array.isArray(reply.destinationResponses) ? reply.destinationResponses : [];
      const failed = destinations.find((entry) =>
        typeof entry !== "object" || entry === null ||
        (entry as Record<string, unknown>).statusCode !== "S1000"
      ) as Record<string, unknown> | undefined;
      if (destinations.length === 0 || failed) {
        const code = typeof failed?.statusCode === "string" ? failed.statusCode : "APPLINK_UNAVAILABLE";
        throw new ApiError(
          code,
          "The message was not accepted for delivery.",
          statusFor(code),
          transient(code),
        );
      }
      return { requestId: stringField(reply, "requestId") };
    },
  };
}
