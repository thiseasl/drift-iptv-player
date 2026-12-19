import { isYearlySubscriptionManageable } from "./yearly-subscription.ts";

function assertEqual(
  actual: boolean,
  expected: boolean,
  message: string,
): void {
  if (actual !== expected) {
    throw new Error(`${message}: expected ${expected}, received ${actual}`);
  }
}

Deno.test("active and recoverable yearly subscriptions remain manageable", () => {
  for (
    const status of [
      "active",
      "past_due",
      "unpaid",
      "trialing",
      "incomplete",
      "paused",
    ]
  ) {
    assertEqual(
      isYearlySubscriptionManageable(status, null, 1_000),
      true,
      status,
    );
  }
});

Deno.test("canceled subscription remains manageable through paid period end", () => {
  assertEqual(
    isYearlySubscriptionManageable(
      "canceled",
      "2026-12-20T00:00:00.000Z",
      Date.parse("2026-12-19T00:00:00.000Z"),
    ),
    true,
    "future paid-through date",
  );
});

Deno.test("expired canceled subscription can be purchased again", () => {
  assertEqual(
    isYearlySubscriptionManageable(
      "canceled",
      "2026-12-18T00:00:00.000Z",
      Date.parse("2026-12-19T00:00:00.000Z"),
    ),
    false,
    "expired paid-through date",
  );
});

Deno.test("unknown, missing and malformed subscription states are not manageable", () => {
  assertEqual(
    isYearlySubscriptionManageable(null, null, 1_000),
    false,
    "missing status",
  );
  assertEqual(
    isYearlySubscriptionManageable("incomplete_expired", null, 1_000),
    false,
    "incomplete expired status",
  );
  assertEqual(
    isYearlySubscriptionManageable("canceled", "not-a-date", 1_000),
    false,
    "malformed paid-through date",
  );
});
