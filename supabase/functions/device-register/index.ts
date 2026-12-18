const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const platforms = new Set([
  "android",
  "android_tv",
  "fire_tv_android",
  "fire_tv_vega",
  "ios",
  "ipados",
  "tvos",
  "tizen",
  "webos",
  "roku",
  "vidaa",
  "macos",
  "whale",
  "titan",
  "web_tv",
  "windows",
]);

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: corsHeaders,
  });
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
    return json(503, { error: "device_service_not_configured" });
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

  const installationId = input.installationId;
  const platform = input.platform;
  const deviceName = input.deviceName;
  const appVersion = input.appVersion;
  if (
    typeof installationId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      .test(installationId)
  ) {
    return json(400, { error: "invalid_installation_id" });
  }
  if (typeof platform !== "string" || !platforms.has(platform)) {
    return json(400, { error: "unsupported_platform" });
  }
  if (
    deviceName !== undefined &&
    (typeof deviceName !== "string" || deviceName.length > 120)
  ) {
    return json(400, { error: "invalid_device_name" });
  }
  if (
    appVersion !== undefined &&
    (typeof appVersion !== "string" || appVersion.length > 40)
  ) {
    return json(400, { error: "invalid_app_version" });
  }

  // Read first so a previously revoked registration cannot be reactivated by
  // the upsert's merge semantics.
  const lookup = new URL("/rest/v1/drift_devices", supabaseUrl);
  lookup.searchParams.set(
    "select",
    "id,platform,device_name,last_seen_at,activation_code,revoked_at",
  );
  lookup.searchParams.set("user_id", `eq.${user.id}`);
  lookup.searchParams.set("installation_id", `eq.${installationId}`);
  const existingResponse = await fetch(lookup, {
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
    },
  });
  if (!existingResponse.ok) {
    return json(503, { error: "device_lookup_failed" });
  }
  const existing = await existingResponse.json() as Array<{
    id: string;
    platform: string;
    device_name: string | null;
    last_seen_at: string;
    activation_code: string;
    revoked_at: string | null;
  }>;

  if (existing[0]?.revoked_at) {
    return json(409, { error: "device_registration_permanently_revoked" });
  }

  const endpoint = new URL("/rest/v1/drift_devices", supabaseUrl);
  endpoint.searchParams.set("on_conflict", "user_id,installation_id");
  const response = await fetch(endpoint, {
    method: "POST",
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
      "Content-Type": "application/json",
      Prefer: "resolution=merge-duplicates,return=representation",
    },
    body: JSON.stringify({
      user_id: user.id,
      installation_id: installationId,
      platform,
      device_name: deviceName ?? null,
      app_version: appVersion ?? null,
      last_seen_at: new Date().toISOString(),
    }),
  });
  if (!response.ok) {
    return json(503, { error: "device_registration_failed" });
  }

  const rows = await response.json() as Array<{
    id: string;
    platform: string;
    device_name: string | null;
    last_seen_at: string;
    activation_code: string;
  }>;
  const device = rows[0];
  if (!device) return json(503, { error: "device_registration_failed" });

  const trialResponse = await fetch(
    new URL("/rest/v1/rpc/grant_drift_device_trial", supabaseUrl),
    {
      method: "POST",
      headers: {
        apikey: serviceRoleKey,
        Authorization: `Bearer ${serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ p_device_id: device.id }),
    },
  );
  if (!trialResponse.ok) {
    return json(503, { error: "device_trial_initialization_failed" });
  }

  return json(200, {
    device: {
      id: device.id,
      deviceId: device.activation_code,
      platform: device.platform,
      deviceName: device.device_name,
      lastSeenAt: device.last_seen_at,
    },
    licencePolicy: "permanent_single_device_non_transferable",
  });
});
