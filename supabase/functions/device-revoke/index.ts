// Customer-facing device replacement/revocation is intentionally unavailable.
// Licence binding is permanent: revoking a device must never make its purchase
// transferable to another installation. Administrative fraud/support tooling,
// if required, must be implemented separately with audited service-role access.
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return new Response(JSON.stringify({ error: "method_not_allowed" }), {
      status: 405,
      headers: corsHeaders,
    });
  }
  return new Response(
    JSON.stringify({
      error: "device_replacement_not_supported",
      message:
        "DRIFT licences are permanently bound to the activated device and cannot be transferred or replaced.",
    }),
    {
      status: 410,
      headers: corsHeaders,
    },
  );
});
