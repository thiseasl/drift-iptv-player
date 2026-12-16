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

  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return json(401, { error: "authentication_required" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return json(503, { error: "entitlement_service_not_configured" });
  }

  // Resolve the caller through Supabase Auth; never trust a user ID in the body.
  const userResponse = await fetch(new URL("/auth/v1/user", supabaseUrl), {
    headers: { apikey: anonKey, Authorization: authorization },
  });
  if (!userResponse.ok) return json(401, { error: "invalid_session" });

  const user = await userResponse.json() as { id?: string };
  if (!user.id) return json(401, { error: "invalid_session" });

  const grantsUrl = new URL("/rest/v1/drift_entitlement_grants", supabaseUrl);
  grantsUrl.searchParams.set(
    "select",
    "entitlement_type,status,source_store,product_key,starts_at,expires_at,verified_at,revoked_at",
  );
  grantsUrl.searchParams.set("user_id", `eq.${user.id}`);
  grantsUrl.searchParams.set("order", "starts_at.desc");

  const grantsResponse = await fetch(grantsUrl, {
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
    },
  });
  if (!grantsResponse.ok) {
    return json(503, { error: "entitlement_lookup_failed" });
  }

  const grants = await grantsResponse.json() as Grant[];
  const now = Date.now();
  const selected = resolveActiveGrant(grants, now);
  return json(200, {
    entitlement: selected
      ? {
        type: selected.entitlement_type,
        active: true,
        source: selected.source_store,
        productKey: selected.product_key,
        startsAt: selected.starts_at,
        expiresAt: selected.expires_at,
        verifiedAt: selected.verified_at,
        status: selected.status,
      }
      : {
        type: "FREE",
        active: false,
        source: null,
        productKey: null,
        startsAt: null,
        expiresAt: null,
        verifiedAt: null,
        status: "none",
      },
    checkedAt: new Date(now).toISOString(),
  });
});
