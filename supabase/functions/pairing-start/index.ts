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
  const websiteUrl = Deno.env.get("DRIFT_WEBSITE_URL");
  const websiteCheckoutEnabled =
    Deno.env.get("DRIFT_WEBSITE_CHECKOUT_ENABLED") === "true";
  if (!websiteCheckoutEnabled) {
    return json(503, { error: "website_checkout_disabled" });
  }
  if (!supabaseUrl || !serviceKey || !websiteUrl) {
    return json(503, { error: "activation_service_not_configured" });
  }

  let website: URL;
  try {
    website = new URL(websiteUrl);
  } catch {
    return json(503, { error: "website_url_invalid" });
  }
  if (website.protocol !== "https:" || website.username || website.password) {
    return json(503, { error: "website_url_invalid" });
  }

  let input: Record<string, unknown>;
  try {
    input = await request.json() as Record<string, unknown>;
  } catch {
    return json(400, { error: "invalid_json" });
  }
  const clientIp = request.headers.get("cf-connecting-ip") ??
    request.headers.get("x-forwarded-for")?.split(",")[0]?.trim();
  if (!clientIp) {
    return json(503, { error: "activation_rate_limit_unavailable" });
  }
  const ipDigest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(`${serviceKey}:${clientIp}`),
  );
  const ipHash = Array.from(
    new Uint8Array(ipDigest),
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
  const rateResponse = await fetch(
    new URL("/rest/v1/rpc/allow_drift_pairing_attempt", supabaseUrl),
    {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ p_ip_hash: ipHash }),
    },
  );
  if (!rateResponse.ok) {
    return json(503, { error: "activation_rate_limit_unavailable" });
  }
  if (await rateResponse.json() !== true) {
    return json(429, { error: "too_many_activation_attempts" });
  }

  const activationCode = input.deviceId;
  if (
    typeof activationCode !== "string" ||
    !/^DRFT-[A-F0-9]{4}(?:-[A-F0-9]{4}){5}$/i.test(activationCode.trim())
  ) {
    return json(400, { error: "invalid_device_id" });
  }

  const deviceUrl = new URL("/rest/v1/drift_devices", supabaseUrl);
  deviceUrl.searchParams.set(
    "select",
    "id,activation_code,platform,revoked_at",
  );
  deviceUrl.searchParams.set(
    "activation_code",
    `eq.${activationCode.trim().toUpperCase()}`,
  );
  const deviceResponse = await fetch(deviceUrl, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!deviceResponse.ok) {
    return json(503, { error: "device_lookup_failed" });
  }
  const devices = await deviceResponse.json() as Array<{
    id: string;
    activation_code: string;
    platform: string;
    revoked_at: string | null;
  }>;
  const device = devices[0];
  if (!device || device.revoked_at) {
    return json(404, { error: "device_not_found" });
  }

  const tokenBytes = crypto.getRandomValues(new Uint8Array(32));
  const token = Array.from(
    tokenBytes,
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(token),
  );
  const tokenHash = Array.from(
    new Uint8Array(digest),
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");
  const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString();
  const insert = await fetch(
    new URL("/rest/v1/drift_pairing_sessions", supabaseUrl),
    {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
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
  if (!insert.ok) return json(503, { error: "pairing_session_create_failed" });

  const activationUrl = new URL("/activate", website.origin);
  activationUrl.searchParams.set("token", token);
  return json(200, {
    deviceId: device.activation_code,
    platform: device.platform,
    activationUrl: activationUrl.toString(),
    expiresAt,
    expiresInSeconds: 600,
  });
});
