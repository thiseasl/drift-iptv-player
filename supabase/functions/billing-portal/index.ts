import { isStripeTestSecretKey } from "../_shared/stripe-mode.ts";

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
  const websiteUrl = Deno.env.get("DRIFT_WEBSITE_URL");
  if (!supabaseUrl || !serviceKey || !stripeSecret || !websiteUrl) {
    return json(503, { error: "billing_portal_not_configured" });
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
  if (typeof token !== "string" || !/^[a-f0-9]{64}$/.test(token)) {
    return json(400, { error: "invalid_pairing_token" });
  }
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(token),
  );
  const tokenHash = Array.from(
    new Uint8Array(digest),
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");
  const sessionUrl = new URL("/rest/v1/drift_pairing_sessions", supabaseUrl);
  sessionUrl.searchParams.set("select", "device_id,expires_at");
  sessionUrl.searchParams.set("token_hash", `eq.${tokenHash}`);
  const sessionResponse = await fetch(sessionUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!sessionResponse.ok) {
    return json(503, { error: "pairing_lookup_failed" });
  }
  const sessions = await sessionResponse.json() as Array<{
    device_id: string;
    expires_at: string;
  }>;
  const session = sessions[0];
  if (!session || Date.parse(session.expires_at) <= Date.now()) {
    return json(410, { error: "pairing_session_expired" });
  }

  const purchaseUrl = new URL("/rest/v1/drift_website_purchases", supabaseUrl);
  purchaseUrl.searchParams.set("select", "provider_customer_id");
  purchaseUrl.searchParams.set("device_id", `eq.${session.device_id}`);
  purchaseUrl.searchParams.set("status", "eq.paid");
  purchaseUrl.searchParams.set("product_key", "eq.drift_premium_yearly");
  purchaseUrl.searchParams.set("device_id", `eq.${session.device_id}`);
  purchaseUrl.searchParams.set("provider", "eq.stripe");
  purchaseUrl.searchParams.set("provider_customer_id", "not.is.null");
  purchaseUrl.searchParams.set("order", "created_at.desc");
  purchaseUrl.searchParams.set("limit", "1");
  const purchaseResponse = await fetch(purchaseUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!purchaseResponse.ok) {
    return json(503, { error: "purchase_lookup_failed" });
  }
  const purchases = await purchaseResponse.json() as Array<{
    provider_customer_id: string;
  }>;
  const customerId = purchases[0]?.provider_customer_id;
  if (!customerId) {
    return json(404, { error: "billing_customer_not_found" });
  }

  const website = new URL(websiteUrl);
  if (website.protocol !== "https:" || website.username || website.password) {
    return json(503, { error: "website_url_invalid" });
  }
  const form = new URLSearchParams();
  form.set("customer", customerId);
  form.set(
    "return_url",
    new URL(
      `/activate?token=${encodeURIComponent(token)}`,
      website.origin,
    ).toString(),
  );
  const response = await fetch(
    "https://api.stripe.com/v1/billing_portal/sessions",
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${stripeSecret}`,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: form,
    },
  );
  const result = await response.json() as {
    url?: string;
    error?: { message?: string };
  };
  if (!response.ok || !result.url) {
    return json(502, {
      error: "billing_portal_create_failed",
      detail: result.error?.message ?? null,
    });
  }
  return json(200, { portalUrl: result.url });
});
