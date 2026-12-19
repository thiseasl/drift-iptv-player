import { assertEquals } from "jsr:@std/assert";
import { isYearlySubscriptionManageable } from "./yearly-subscription.ts";

Deno.test("active and recoverable yearly subscriptions remain manageable", () => {
  for (const status of ["active", "past_due", "unpaid", "trialing", "incomplete", "paused"]) {
    assertEquals(isYearlySubscriptionManageable(status, null, 1_000), true, status);
  }
});

Deno.test("canceled subscription remains manageable through paid period end", () => {
  assertEquals(
    isYearlySubscriptionManageable("canceled", "2026-12-20T00:00:00.000Z", Date.parse("2026-12-19T00:00:00.000Z")),
    true,
  );
});

Deno.test("expired canceled subscription can be purchased again", () => {
  assertEquals(
    isYearlySubscriptionManageable("canceled", "2026-12-18T00:00:00.000Z", Date.parse("2026-12-19T00:00:00.000Z")),
    false,
  );
});

Deno.test("unknown, missing and malformed subscription states are not manageable", () => {
  assertEquals(isYearlySubscriptionManageable(null, null, 1_000), false);
  assertEquals(isYearlySubscriptionManageable("incomplete_expired", null, 1_000), false);
  assertEquals(isYearlySubscriptionManageable("canceled", "not-a-date", 1_000), false);
});
