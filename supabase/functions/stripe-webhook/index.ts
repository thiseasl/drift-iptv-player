import {
  isStripeLiveMode,
  isStripeTestSecretKey,
} from "../_shared/stripe-mode.ts";

const corsHeaders = { "Content-Type": "application/json" };

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function hex(bytes: Uint8Array): string {
  return Array.from(
    bytes,
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");
}

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

async function verifyStripeSignature(
  raw: string,
  header: string,
  secret: string,
): Promise<boolean> {
  const values = header.split(",").map((part) => part.trim().split("="));
  const timestamp = values.find(([key]) => key === "t")?.[1];
  const signatures = values.filter(([key]) => key === "v1").map(([, value]) =>
    value
  );
  if (!timestamp || signatures.length === 0 || !/^\d+$/.test(timestamp)) {
    return false;
  }
  if (Math.abs(Date.now() / 1000 - Number(timestamp)) > 300) return false;

  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signed = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(`${timestamp}.${raw}`),
  );
  const expected = hex(new Uint8Array(signed));
  return signatures.some((signature) => safeEqual(signature, expected));
}

Deno.serve(async (request: Request) => {
  if (request.method !== "POST") {
    return json(405, { error: "method_not_allowed" });
  }
  const stripeSecret = Deno.env.get("STRIPE_SECRET_KEY");
  const webhookSecret = Deno.env.get("STRIPE_WEBHOOK_SECRET");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!stripeSecret || !webhookSecret || !supabaseUrl || !serviceKey) {
    return json(503, { error: "webhook_not_configured" });
  }
  if (!isStripeTestSecretKey(stripeSecret)) {
    return json(503, { error: "stripe_test_mode_required" });
  }

  const raw = await request.text();
  const signature = request.headers.get("Stripe-Signature") ?? "";
  if (!await verifyStripeSignature(raw, signature, webhookSecret)) {
    return json(400, { error: "invalid_signature" });
  }

  let event: Record<string, unknown>;
  try {
    event = JSON.parse(raw) as Record<string, unknown>;
  } catch {
    return json(400, { error: "invalid_event" });
  }
  const eventId = event.id;
  const eventType = event.type;
  const data = event.data as { object?: Record<string, unknown> } | undefined;
  const object = data?.object ?? {};
  if (typeof eventId !== "string" || typeof eventType !== "string") {
    return json(400, { error: "invalid_event" });
  }
  if (isStripeLiveMode(event.livemode)) {
    return json(400, { error: "stripe_test_mode_required" });
  }

  let checkoutId: string | null = null;
  let paymentId: string | null = null;
  let customerId: string | null = null;
  let subscriptionId: string | null = null;
  let subscriptionStatus: string | null = null;
  let periodEnd: string | null = null;
  let purchaseStatus: string | null = null;

  if (
    eventType === "checkout.session.completed" ||
    eventType === "checkout.session.async_payment_succeeded"
  ) {
    checkoutId = typeof object.id === "string" ? object.id : null;
    paymentId = typeof object.payment_intent === "string"
      ? object.payment_intent
      : null;
    customerId = typeof object.customer === "string" ? object.customer : null;
    subscriptionId = typeof object.subscription === "string"
      ? object.subscription
      : null;
    purchaseStatus = eventType === "checkout.session.async_payment_succeeded" ||
        object.payment_status === "paid"
      ? "paid"
      : null;
    if (subscriptionId) {
      const subResponse = await fetch(
        `https://api.stripe.com/v1/subscriptions/${subscriptionId}`,
        {
          headers: { Authorization: `Bearer ${stripeSecret}` },
        },
      );
      if (!subResponse.ok) {
        return json(502, { error: "subscription_verification_failed" });
      }
      const sub = await subResponse.json() as {
        status?: string;
        current_period_end?: number;
      };
      subscriptionStatus = sub.status ?? null;
      periodEnd = typeof sub.current_period_end === "number"
        ? new Date(sub.current_period_end * 1000).toISOString()
        : null;
    }
  } else if (eventType === "checkout.session.async_payment_failed") {
    checkoutId = typeof object.id === "string" ? object.id : null;
    purchaseStatus = "failed";
  } else if (eventType.startsWith("customer.subscription.")) {
    subscriptionId = typeof object.id === "string" ? object.id : null;
    subscriptionStatus = typeof object.status === "string"
      ? object.status
      : null;
    periodEnd = typeof object.current_period_end === "number"
      ? new Date(object.current_period_end * 1000).toISOString()
      : null;
    customerId = typeof object.customer === "string" ? object.customer : null;
    purchaseStatus = "paid";
  } else if (
    eventType === "invoice.paid" || eventType === "invoice.payment_failed"
  ) {
    subscriptionId = typeof object.subscription === "string"
      ? object.subscription
      : null;
    customerId = typeof object.customer === "string" ? object.customer : null;
    paymentId = typeof object.payment_intent === "string"
      ? object.payment_intent
      : null;
    if (!subscriptionId) return json(200, { received: true, ignored: true });
    const subResponse = await fetch(
      `https://api.stripe.com/v1/subscriptions/${subscriptionId}`,
      {
        headers: { Authorization: `Bearer ${stripeSecret}` },
      },
    );
    if (!subResponse.ok) {
      return json(502, { error: "subscription_verification_failed" });
    }
    const sub = await subResponse.json() as {
      status?: string;
      current_period_end?: number;
    };
    subscriptionStatus = eventType === "invoice.payment_failed"
      ? "past_due"
      : (sub.status ?? "active");
    periodEnd = typeof sub.current_period_end === "number"
      ? new Date(sub.current_period_end * 1000).toISOString()
      : null;
    purchaseStatus = "paid";
  } else if (
    eventType === "charge.refunded" || eventType === "charge.dispute.created"
  ) {
    paymentId = typeof object.payment_intent === "string"
      ? object.payment_intent
      : null;
    const invoiceId = typeof object.invoice === "string"
      ? object.invoice
      : null;
    if (invoiceId) {
      const invoiceResponse = await fetch(
        `https://api.stripe.com/v1/invoices/${invoiceId}`,
        {
          headers: { Authorization: `Bearer ${stripeSecret}` },
        },
      );
      if (!invoiceResponse.ok) {
        return json(502, { error: "invoice_verification_failed" });
      }
      const invoice = await invoiceResponse.json() as {
        subscription?: string | null;
        payment_intent?: string | null;
      };
      subscriptionId = typeof invoice.subscription === "string"
        ? invoice.subscription
        : null;
      if (!paymentId && typeof invoice.payment_intent === "string") {
        paymentId = invoice.payment_intent;
      }
    }
    purchaseStatus = eventType === "charge.refunded" ? "refunded" : "disputed";
  } else {
    return json(200, { received: true, ignored: true });
  }

  const eventInsert = await fetch(
    new URL("/rest/v1/drift_entitlement_events", supabaseUrl),
    {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
        Prefer: "resolution=ignore-duplicates,return=minimal",
      },
      body: JSON.stringify({
        source_store: "website",
        external_event_id: eventId,
        event_type: eventType,
      }),
    },
  );
  if (!eventInsert.ok) {
    return json(503, { error: "event_ledger_write_failed" });
  }

  const eventLookup = new URL("/rest/v1/drift_entitlement_events", supabaseUrl);
  eventLookup.searchParams.set("select", "processed_at");
  eventLookup.searchParams.set("source_store", "eq.website");
  eventLookup.searchParams.set("external_event_id", `eq.${eventId}`);
  const eventStateResponse = await fetch(eventLookup, {
    headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
  });
  if (!eventStateResponse.ok) {
    return json(503, { error: "event_ledger_lookup_failed" });
  }
  const eventStates = await eventStateResponse.json() as Array<{
    processed_at: string | null;
  }>;
  if (eventStates[0]?.processed_at) {
    return json(200, { received: true, duplicate: true });
  }

  if (purchaseStatus) {
    const rpc = await fetch(
      new URL("/rest/v1/rpc/apply_drift_website_purchase_event", supabaseUrl),
      {
        method: "POST",
        headers: {
          apikey: serviceKey,
          Authorization: `Bearer ${serviceKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          p_checkout_id: checkoutId,
          p_payment_id: paymentId,
          p_customer_id: customerId,
          p_subscription_id: subscriptionId,
          p_subscription_status: subscriptionStatus,
          p_period_end: periodEnd,
          p_purchase_status: purchaseStatus,
          p_event_created_at: typeof event.created === "number"
            ? new Date(event.created * 1000).toISOString()
            : null,
        }),
      },
    );
    if (!rpc.ok) {
      return json(503, { error: "purchase_entitlement_update_failed" });
    }
  }

  const mark = await fetch(
    new URL(
      `/rest/v1/drift_entitlement_events?source_store=eq.website&external_event_id=eq.${
        encodeURIComponent(eventId)
      }`,
      supabaseUrl,
    ),
    {
      method: "PATCH",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
        Prefer: "return=minimal",
      },
      body: JSON.stringify({ processed_at: new Date().toISOString() }),
    },
  );
  if (!mark.ok) {
    return json(503, { error: "event_ledger_complete_failed" });
  }
  return json(200, { received: true });
});
