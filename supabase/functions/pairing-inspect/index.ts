import { isYearlySubscriptionManageable } from "../_shared/yearly-subscription.ts";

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
  if (!supabaseUrl || !serviceKey) {
    return json(503, { error: "activation_service_not_configured" });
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
  const pairingUrl = new URL("/rest/v1/drift_pairing_sessions", supabaseUrl);
  pairingUrl.searchParams.set("select", "device_id,expires_at,redeemed_at");
  pairingUrl.searchParams.set("token_hash", `eq.${tokenHash}`);
  const pairingResponse = await fetch(pairingUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!pairingResponse.ok) {
    return json(503, { error: "pairing_lookup_failed" });
  }
  const sessions = await pairingResponse.json() as Array<{
    device_id: string;
    expires_at: string;
    redeemed_at: string | null;
  }>;
  const session = sessions[0];
  if (!session) {
    return json(404, { error: "pairing_session_not_found" });
  }
  if (session.redeemed_at || Date.parse(session.expires_at) <= Date.now()) {
    return json(410, { error: "pairing_session_expired" });
  }

  const deviceUrl = new URL("/rest/v1/drift_devices", supabaseUrl);
  deviceUrl.searchParams.set("select", "activation_code,platform,revoked_at");
  deviceUrl.searchParams.set("id", `eq.${session.device_id}`);
  const deviceResponse = await fetch(deviceUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!deviceResponse.ok) {
    return json(503, { error: "device_lookup_failed" });
  }
  const devices = await deviceResponse.json() as Array<{
    activation_code: string;
    platform: string;
    revoked_at: string | null;
  }>;
  const device = devices[0];
  if (!device || device.revoked_at) {
    return json(410, { error: "device_unavailable" });
  }
  const purchaseUrl = new URL("/rest/v1/drift_website_purchases", supabaseUrl);
  purchaseUrl.searchParams.set(
    "select",
    "product_key,status,subscription_status,current_period_end",
  );
  purchaseUrl.searchParams.set("device_id", `eq.${session.device_id}`);
  purchaseUrl.searchParams.set("status", "eq.paid");
  const purchaseResponse = await fetch(purchaseUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!purchaseResponse.ok) {
    return json(503, { error: "purchase_lookup_failed" });
  }
  const purchases = await purchaseResponse.json() as Array<{
    product_key: string;
    status: string;
    subscription_status: string | null;
    current_period_end: string | null;
  }>;
  // Keep the management action available until the already-paid period ends.
  // Once a canceled subscription has expired, let the customer buy yearly again.
  const hasYearlyPurchase = purchases.some((p) =>
    p.product_key === "drift_premium_yearly" &&
    isYearlySubscriptionManageable(
      p.subscription_status,
      p.current_period_end,
    )
  );
  const hasLifetimePurchase = purchases.some((p) =>
    p.product_key === "drift_premium_lifetime"
  );

  return json(200, {
    deviceId: device.activation_code,
    platform: device.platform,
    hasYearlyPurchase,
    hasLifetimePurchase,
    expiresAt: session.expires_at,
    purchaseOptions: [
      { key: "drift_premium_yearly", displayPrice: "€9.99/year" },
      { key: "drift_premium_lifetime", displayPrice: "€24.99 one-time" },
    ],
    productNotice:
      "DRIFT Premium unlocks the player software only. It does not include channels, playlists or streaming content.",
    licenceNotice:
      "This licence is permanently bound to this device and cannot be transferred.",
  });
});
