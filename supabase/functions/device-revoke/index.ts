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
    return json(503, { error: "device_service_not_configured" });
  }

  const userResponse = await fetch(new URL("/auth/v1/user", supabaseUrl), {
    headers: { apikey: anonKey, Authorization: authorization },
  });
  if (!userResponse.ok) return json(401, { error: "invalid_session" });
  const user = await userResponse.json() as { id?: string };
  if (!user.id) return json(401, { error: "invalid_session" });

  let input: Record<string, unknown>;
  try {
    input = await request.json() as Record<string, unknown>;
  } catch {
    return json(400, { error: "invalid_json" });
  }
  const deviceId = input.deviceId;
  if (
    typeof deviceId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
      .test(deviceId)
  ) {
    return json(400, { error: "invalid_device_id" });
  }

  const endpoint = new URL("/rest/v1/drift_devices", supabaseUrl);
  endpoint.searchParams.set("id", `eq.${deviceId}`);
  endpoint.searchParams.set("user_id", `eq.${user.id}`);
  const response = await fetch(endpoint, {
    method: "PATCH",
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
      "Content-Type": "application/json",
      Prefer: "return=representation",
    },
    body: JSON.stringify({ revoked_at: new Date().toISOString() }),
  });
  if (!response.ok) return json(503, { error: "device_revocation_failed" });
  const rows = await response.json() as Array<{ id: string }>;
  if (rows.length === 0) return json(404, { error: "device_not_found" });
  return json(200, { revoked: true, deviceId });
});
