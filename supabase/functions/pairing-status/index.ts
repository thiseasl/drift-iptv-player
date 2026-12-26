import { type Grant, resolveActiveGrant } from "../_shared/entitlements.ts";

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
    return json(503, { error: "pairing_status_not_configured" });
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
  const url = new URL("/rest/v1/drift_pairing_sessions", supabaseUrl);
  url.searchParams.set("select", "device_id,expires_at,redeemed_at");
  url.searchParams.set("token_hash", `eq.${tokenHash}`);
  const response = await fetch(url, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!response.ok) return json(503, { error: "pairing_lookup_failed" });
  const sessions = await response.json() as Array<{
    device_id: string;
    expires_at: string;
    redeemed_at: string | null;
  }>;
  const session = sessions[0];
  if (!session) {
    return json(404, { error: "pairing_session_not_found" });
  }
  // A redeemed checkout may finish after the ten-minute pairing window.
  // Keep status readable for that paid session; unused expired tokens stay closed.
  if (!session.redeemed_at && Date.parse(session.expires_at) <= Date.now()) {
    return json(410, { error: "pairing_session_expired" });
  }

  const deviceUrl = new URL("/rest/v1/drift_devices", supabaseUrl);
  deviceUrl.searchParams.set("select", "revoked_at");
  deviceUrl.searchParams.set("id", `eq.${session.device_id}`);
  const deviceResponse = await fetch(deviceUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!deviceResponse.ok) {
    return json(503, { error: "device_lookup_failed" });
  }
  const devices = await deviceResponse.json() as Array<
    { revoked_at: string | null }
  >;
  if (!devices[0] || devices[0].revoked_at) {
    return json(200, { active: false, expiresAt: null });
  }

  const grantsUrl = new URL("/rest/v1/drift_entitlement_grants", supabaseUrl);
  grantsUrl.searchParams.set(
    "select",
    "entitlement_type,status,source_store,product_key,starts_at,expires_at,verified_at,revoked_at",
  );
  grantsUrl.searchParams.set("device_id", `eq.${session.device_id}`);
  grantsUrl.searchParams.set("source_store", "eq.website");
  grantsUrl.searchParams.set("order", "starts_at.desc");
  const grantsResponse = await fetch(grantsUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!grantsResponse.ok) {
    return json(503, { error: "entitlement_lookup_failed" });
  }
  const grants = await grantsResponse.json() as Grant[];
  const selected = resolveActiveGrant(grants, Date.now());
  return json(200, {
    active: selected !== null,
    expiresAt: selected?.expires_at ?? null,
    entitlementType: selected?.entitlement_type ?? null,
  });
});
