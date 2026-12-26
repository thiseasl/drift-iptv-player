import {
  isStripeLiveMode,
  isStripeTestSecretKey,
} from "../_shared/stripe-mode.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return json(405, { error: "method_not_allowed" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const stripeSecret = Deno.env.get("STRIPE_SECRET_KEY");
  const yearlyPrice = Deno.env.get("STRIPE_PRICE_YEARLY");
  const lifetimePrice = Deno.env.get("STRIPE_PRICE_LIFETIME");
  const websiteUrl = Deno.env.get("DRIFT_WEBSITE_URL");
  const websiteCheckoutEnabled =
    Deno.env.get("DRIFT_WEBSITE_CHECKOUT_ENABLED") === "true";
  if (!websiteCheckoutEnabled) {
    return json(503, { error: "website_checkout_disabled" });
  }
  if (
    !supabaseUrl || !serviceKey || !stripeSecret || !yearlyPrice ||
    !lifetimePrice || !websiteUrl
  ) {
    return json(503, { error: "checkout_not_configured" });
  }
  if (!isStripeTestSecretKey(stripeSecret)) {
    return json(503, { error: "stripe_test_mode_required" });
  }

  let input: Record<string, unknown>;
  try {
    input = await request.json() as Record<string, unknown>;
  } catch {
    return json(400, { error: "invalid_json" });
  }
  const token = input.token;
  const productKey = input.productKey;
  const attemptId = input.attemptId;
  if (typeof token !== "string" || !/^[a-f0-9]{64}$/.test(token)) {
    return json(400, { error: "invalid_pairing_token" });
  }
  if (
    typeof attemptId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      .test(attemptId)
  ) {
    return json(400, { error: "invalid_checkout_attempt" });
  }
  if (
    productKey !== "drift_premium_yearly" &&
    productKey !== "drift_premium_lifetime"
  ) {
    return json(400, { error: "invalid_product" });
  }

  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(token),
  );
  const tokenHash = Array.from(
    new Uint8Array(digest),
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");
  const pairingUrl = new URL("/rest/v1/drift_pairing_sessions", supabaseUrl);
  pairingUrl.searchParams.set("select", "id,device_id,expires_at,redeemed_at");
  pairingUrl.searchParams.set("token_hash", `eq.${tokenHash}`);
  const pairingResponse = await fetch(pairingUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!pairingResponse.ok) {
    return json(503, { error: "pairing_lookup_failed" });
  }
  const sessions = await pairingResponse.json() as Array<{
    id: string;
    device_id: string;
    expires_at: string;
    redeemed_at: string | null;
  }>;
  const session = sessions[0];
  if (!session) return json(404, { error: "pairing_session_not_found" });
  if (session.redeemed_at || Date.parse(session.expires_at) <= Date.now()) {
    return json(410, { error: "pairing_session_expired" });
  }

  const deviceUrl = new URL("/rest/v1/drift_devices", supabaseUrl);
  deviceUrl.searchParams.set("select", "id,activation_code,revoked_at");
  deviceUrl.searchParams.set("id", `eq.${session.device_id}`);
  const deviceResponse = await fetch(deviceUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!deviceResponse.ok) {
    return json(503, { error: "device_lookup_failed" });
  }
  const devices = await deviceResponse.json() as Array<{
    id: string;
    activation_code: string;
    revoked_at: string | null;
  }>;
  const device = devices[0];
  if (!device || device.revoked_at) {
    return json(410, { error: "device_unavailable" });
  }

  const website = new URL(websiteUrl);
  if (website.protocol !== "https:" || website.username || website.password) {
    return json(503, { error: "website_url_invalid" });
  }
  if (productKey === "drift_premium_yearly") {
    const existingSubscriptionUrl = new URL(
      "/rest/v1/drift_website_purchases",
      supabaseUrl,
    );
    existingSubscriptionUrl.searchParams.set(
      "select",
      "id,subscription_status",
    );
    existingSubscriptionUrl.searchParams.set("device_id", `eq.${device.id}`);
    existingSubscriptionUrl.searchParams.set(
      "product_key",
      "eq.drift_premium_yearly",
    );
    existingSubscriptionUrl.searchParams.set("provider", "eq.stripe");
    existingSubscriptionUrl.searchParams.set("status", "eq.paid");
    existingSubscriptionUrl.searchParams.set(
      "provider_subscription_id",
      "not.is.null",
    );
    // Do not create overlapping yearly subscriptions. A canceled subscription
    // still blocks a new purchase until its already-paid period has ended.
    const now = new Date().toISOString();
    existingSubscriptionUrl.searchParams.set(
      "or",
      `(subscription_status.in.(active,past_due,unpaid,trialing,incomplete,paused),and(subscription_status.eq.canceled,current_period_end.gt.${now}))`,
    );
    existingSubscriptionUrl.searchParams.set("limit", "1");
    const existingSubscriptionResponse = await fetch(
      existingSubscriptionUrl,
      {
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
        },
      },
    );
    if (!existingSubscriptionResponse.ok) {
      return json(503, { error: "subscription_lookup_failed" });
    }
    const existingSubscriptions = await existingSubscriptionResponse
      .json() as Array<{
        id: string;
        subscription_status: string | null;
      }>;
    if (existingSubscriptions.length > 0) {
      return json(409, {
        error: "yearly_subscription_already_exists",
        message:
          "A yearly DRIFT Premium subscription is already linked to this device. Use Manage yearly subscription to update or cancel it.",
      });
    }
  }

  if (productKey === "drift_premium_lifetime") {
    const existingLifetimeUrl = new URL(
      "/rest/v1/drift_website_purchases",
      supabaseUrl,
    );
    existingLifetimeUrl.searchParams.set("select", "id");
    existingLifetimeUrl.searchParams.set("device_id", `eq.${device.id}`);
    existingLifetimeUrl.searchParams.set(
      "product_key",
      "eq.drift_premium_lifetime",
    );
    existingLifetimeUrl.searchParams.set("provider", "eq.stripe");
    existingLifetimeUrl.searchParams.set("status", "eq.paid");
    existingLifetimeUrl.searchParams.set("limit", "1");
    const existingLifetimeResponse = await fetch(existingLifetimeUrl, {
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
      },
    });
    if (!existingLifetimeResponse.ok) {
      return json(503, { error: "lifetime_license_lookup_failed" });
    }
    const existingLifetime = await existingLifetimeResponse.json() as Array<{
      id: string;
    }>;
    if (existingLifetime.length > 0) {
      return json(409, {
        error: "lifetime_license_already_exists",
        message: "This device already has a lifetime DRIFT Premium licence.",
      });
    }
  }

  const priceId = productKey === "drift_premium_yearly"
    ? yearlyPrice
    : lifetimePrice;
  const expectedAmount = productKey === "drift_premium_yearly" ? 999 : 2499;
  const priceResponse = await fetch(
    `https://api.stripe.com/v1/prices/${priceId}`,
    { headers: { Authorization: `Bearer ${stripeSecret}` } },
  );
  if (!priceResponse.ok) {
    return json(503, { error: "stripe_price_verification_failed" });
  }
  const configuredPrice = await priceResponse.json() as {
    active?: boolean;
    currency?: string;
    unit_amount?: number;
    livemode?: boolean;
    recurring?: { interval?: string; interval_count?: number } | null;
  };
  const expectedInterval = productKey === "drift_premium_yearly"
    ? "year"
    : null;
  if (isStripeLiveMode(configuredPrice.livemode)) {
    return json(503, { error: "stripe_test_mode_required" });
  }
  if (
    configuredPrice.active !== true ||
    configuredPrice.currency !== "eur" ||
    configuredPrice.unit_amount !== expectedAmount ||
    (configuredPrice.recurring?.interval ?? null) !== expectedInterval ||
    (productKey === "drift_premium_yearly" &&
      configuredPrice.recurring?.interval_count !== 1)
  ) {
    return json(503, { error: "stripe_price_configuration_mismatch" });
  }
  const mode = productKey === "drift_premium_yearly"
    ? "subscription"
    : "payment";
  const form = new URLSearchParams();
  form.set("mode", mode);
  form.set("line_items[0][price]", priceId);
  form.set("line_items[0][quantity]", "1");
  form.set("billing_address_collection", "required");
  form.set("automatic_tax[enabled]", "true");
  form.set("tax_id_collection[enabled]", "true");
  if (mode === "payment") form.set("customer_creation", "always");
  form.set(
    "success_url",
    new URL(
      `/success?token=${
        encodeURIComponent(token)
      }&session_id={CHECKOUT_SESSION_ID}`,
      website.origin,
    ).toString(),
  );
  form.set(
    "cancel_url",
    new URL(
      `/activate?token=${encodeURIComponent(token)}&cancelled=1`,
      website.origin,
    ).toString(),
  );
  form.set("client_reference_id", session.id);
  form.set("metadata[drift_pairing_session_id]", session.id);
  form.set("metadata[drift_device_id]", device.id);
  form.set("metadata[drift_product_key]", productKey);
  if (mode === "subscription") {
    form.set("subscription_data[metadata][drift_device_id]", device.id);
    form.set("subscription_data[metadata][drift_product_key]", productKey);
    form.set(
      "subscription_data[metadata][drift_pairing_session_id]",
      session.id,
    );
  }

  const stripeResponse = await fetch(
    "https://api.stripe.com/v1/checkout/sessions",
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${stripeSecret}`,
        "Content-Type": "application/x-www-form-urlencoded",
        "Idempotency-Key": `drift-${session.id}-${productKey}-${attemptId}`,
      },
      body: form,
    },
  );
  const stripe = await stripeResponse.json() as {
    id?: string;
    url?: string;
    livemode?: boolean;
    payment_intent?: string | null;
    subscription?: string | null;
    customer?: string | null;
    error?: { message?: string };
  };
  if (!stripeResponse.ok || !stripe.id || !stripe.url) {
    return json(502, {
      error: "hosted_checkout_create_failed",
      detail: stripe.error?.message ?? null,
    });
  }
  if (isStripeLiveMode(stripe.livemode)) {
    return json(503, { error: "stripe_test_mode_required" });
  }

  const insertResponse = await fetch(
    new URL("/rest/v1/drift_website_purchases", supabaseUrl),
    {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
        Prefer: "return=minimal",
      },
      body: JSON.stringify({
        provider: "stripe",
        provider_checkout_id: stripe.id,
        provider_payment_id: stripe.payment_intent ?? null,
        provider_customer_id: stripe.customer ?? null,
        provider_subscription_id: stripe.subscription ?? null,
        device_id: device.id,
        pairing_session_id: session.id,
        product_key: productKey,
        status: "pending",
      }),
    },
  );
  if (!insertResponse.ok) {
    return json(503, { error: "purchase_record_create_failed" });
  }

  return json(200, { checkoutUrl: stripe.url, checkoutId: stripe.id });
});
