const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: corsHeaders,
  });
}

function isUuid(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      .test(value);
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
  const websiteUrl = Deno.env.get("DRIFT_WEBSITE_URL");
  const websiteCheckoutEnabled =
    Deno.env.get("DRIFT_WEBSITE_CHECKOUT_ENABLED") === "true";
  if (!websiteCheckoutEnabled) {
    return json(503, { error: "website_checkout_disabled" });
  }
  if (!supabaseUrl || !anonKey || !serviceRoleKey || !websiteUrl) {
    return json(503, { error: "activation_service_not_configured" });
  }

  let website: URL;
  try {
    website = new URL(websiteUrl);
  } catch {
    return json(503, { error: "activation_website_url_invalid" });
  }
  if (website.protocol !== "https:" || website.username || website.password) {
    return json(503, { error: "activation_website_url_invalid" });
  }

  const userResponse = await fetch(new URL("/auth/v1/user", supabaseUrl), {
    headers: { apikey: anonKey, Authorization: authorization },
  });
  if (!userResponse.ok) {
    return json(401, { error: "invalid_session" });
  }
  const user = await userResponse.json() as { id?: string };
  if (!user.id) return json(401, { error: "invalid_session" });

  let input: Record<string, unknown>;
  try {
    input = await request.json() as Record<string, unknown>;
  } catch {
    return json(400, { error: "invalid_json" });
  }
  if (!isUuid(input.deviceId)) {
    return json(400, { error: "invalid_device_id" });
  }

  const deviceUrl = new URL("/rest/v1/drift_devices", supabaseUrl);
  deviceUrl.searchParams.set("select", "id,activation_code,revoked_at");
  deviceUrl.searchParams.set("id", `eq.${input.deviceId}`);
  deviceUrl.searchParams.set("user_id", `eq.${user.id}`);
  const deviceResponse = await fetch(deviceUrl, {
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
    },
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
  if (!device) return json(404, { error: "device_not_found" });
  if (device.revoked_at) {
    return json(403, { error: "device_registration_permanently_revoked" });
  }

  const tokenBytes = crypto.getRandomValues(new Uint8Array(32));
  const token = Array.from(
    tokenBytes,
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(token),
  );
  const tokenHash = Array.from(
    new Uint8Array(digest),
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
  const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString();

  const insertResponse = await fetch(
    new URL("/rest/v1/drift_pairing_sessions", supabaseUrl),
    {
      method: "POST",
      headers: {
        apikey: serviceRoleKey,
        Authorization: `Bearer ${serviceRoleKey}`,
        "Content-Type": "application/json",
        Prefer: "return=minimal",
      },
      body: JSON.stringify({
        token_hash: tokenHash,
        device_id: device.id,
        expires_at: expiresAt,
      }),
    },
  );
  if (!insertResponse.ok) {
    return json(503, { error: "pairing_session_create_failed" });
  }

  const activationUrl = new URL("/activate", website.origin);
  activationUrl.searchParams.set("token", token);
  return json(200, {
    deviceId: device.activation_code,
    activationUrl: activationUrl.toString(),
    expiresAt,
    expiresInSeconds: 600,
    purchaseOptions: [
      { key: "drift_premium_yearly", price: "€9.99/year" },
      { key: "drift_premium_lifetime", price: "€24.99 one-time" },
    ],
    notice:
      "DRIFT Premium unlocks the player software only. No channels or streaming content are included. This licence is permanently bound to this device and cannot be transferred.",
  });
});
